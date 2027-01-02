import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_forms/data/forms/host_offer_event_targets_gateway.dart';
import 'package:catch_forms/data/host_forms_repository.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_definition.dart';
import 'package:catch_forms/domain/forms/host_form_editor.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'pending target edit never saves under the next signed-in manager',
    () async {
      final accounts = StreamController<String?>();
      addTearDown(accounts.close);
      final auth = _Auth('host-one');
      final repository = _TargetRepository();
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWith((ref) => accounts.stream),
          firebaseAuthProvider.overrideWithValue(auth),
          hostFormsRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final accountSubscription = container.listen(uidProvider, (_, _) {});
      addTearDown(accountSubscription.close);
      accounts.add('host-one');
      await container.pump();
      final provider = hostFormEditorControllerProvider('org', 'form');
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      await container.read(provider.future);
      final notifier = container.read(provider.notifier);
      notifier.updateTarget(
        kind: HostFormTargetKind.event,
        eventId: 'event-one',
        accountId: 'host-one',
      );
      expect(
        container.read(provider).requireValue.editor.definition.defaultTargetId,
        'event-one',
      );

      auth.uid = 'host-two';
      expect(await notifier.saveNow(), isFalse);
      accounts.add('host-two');
      await container.pump();
      await container.read(provider.future);
      expect(repository.saves, 0);
      expect(
        container.read(provider).requireValue.editor.definition.defaultTargetId,
        isNull,
      );
    },
  );

  test(
    'old manager save response cannot restore target after account switch',
    () async {
      final accounts = StreamController<String?>();
      addTearDown(accounts.close);
      final auth = _Auth('host-one');
      final pendingSave = Completer<void>();
      final repository = _TargetRepository()..pendingSave = pendingSave;
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWith((ref) => accounts.stream),
          firebaseAuthProvider.overrideWithValue(auth),
          hostFormsRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final accountSubscription = container.listen(uidProvider, (_, _) {});
      addTearDown(accountSubscription.close);
      accounts.add('host-one');
      await container.pump();
      final provider = hostFormEditorControllerProvider('org', 'form');
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      await container.read(provider.future);
      final notifier = container.read(provider.notifier);
      notifier.updateTarget(
        kind: HostFormTargetKind.event,
        eventId: 'event-one',
        accountId: 'host-one',
      );
      final save = notifier.saveNow();
      await flushTestEventQueue();
      expect(repository.saves, 1);

      auth.uid = 'host-two';
      accounts.add('host-two');
      await container.pump();
      pendingSave.complete();
      expect(await save, isFalse);
      await container.read(provider.future);
      expect(repository.reads, greaterThanOrEqualTo(2));
      expect(
        container.read(provider).requireValue.editor.definition.defaultTargetId,
        isNull,
      );
    },
  );

  group('Typing into the draft', () {
    late _TargetRepository repository;
    late ProviderContainer container;
    final provider = hostFormEditorControllerProvider('org', 'form');
    HostFormEditorController editor() => container.read(provider.notifier);
    HostFormEditorState now() => container.read(provider).requireValue;
    HostFormDefinition draft() => now().editor.definition;

    setUp(() async {
      repository = _TargetRepository();
      container = ProviderContainer(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-one')),
          firebaseAuthProvider.overrideWithValue(_Auth('host-one')),
          hostFormsRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(container.listen(uidProvider, (_, _) {}).close);
      await container.read(uidProvider.future);
      addTearDown(container.listen(provider, (_, _) {}).close);
      await container.read(provider.future);
    });

    test('one field is one step to undo', () {
      for (final text in ['S', 'Su', 'Sun']) {
        editor().updateMetadata(title: text);
      }
      editor()
        ..updateMetadata(description: 'A')
        ..updateMetadata(description: 'A run')
        ..undo();
      expect(draft().title, 'Sun');
      expect(draft().description, isNull);
      editor().undo();
      expect(draft().title, 'Community intake');
      expect(now().canUndo, isFalse);
    });

    test(
      'the same field can be undone again after the form is read anew',
      () async {
        editor().updateMetadata(title: 'Sun');
        await editor().reload();
        expect(now().canUndo, isFalse);
        editor().updateMetadata(title: 'Moon');
        expect(now().canUndo, isTrue);
        editor().undo();
        expect(draft().title, 'Community intake');
      },
    );

    test(
      'a save leaves out the outer spaces, and the field keeps them',
      () async {
        editor().updateMetadata(title: '  Sunday Social  ');
        expect(await editor().saveNow(), isTrue);
        expect(repository.saved!.title, 'Sunday Social');
        expect(draft().title, '  Sunday Social  ');
      },
    );

    test(
      'the draft waits while a needed text or the link is half typed',
      () async {
        const pause = Duration(milliseconds: 400);
        editor().updateMetadata(title: '');
        await Future<void>.delayed(pause);
        editor()
          ..updateMetadata(title: 'Sunday Social')
          ..updateMetadata(
            completionAction: HostFormCompletionAction.externalUrl,
            completionActionUrl: 'www',
          );
        await Future<void>.delayed(pause);
        expect(repository.saves, 0);
        expect(now().saveState, HostFormSaveState.dirty);

        editor().updateMetadata(completionActionUrl: 'https://example.com');
        await Future<void>.delayed(pause);
        expect(repository.saves, 1);
        expect(now().saveState, HostFormSaveState.saved);
      },
    );
  });

  test(
    'event target survives draft serialization and changes only explicitly',
    () {
      final reusable = HostFormDefinition.fromMap(const {
        'title': 'Community intake',
        'defaultTargetKind': 'organizer',
        'defaultTargetId': null,
        'futurePolicy': {'scope': 'organizer'},
      });
      final fixed = reusable.withTarget(
        kind: HostFormTargetKind.event,
        eventId: 'event-one',
      );
      final reopened = HostFormDefinition.fromMap(fixed.toJson());
      expect(reopened.defaultTargetKind, HostFormTargetKind.event);
      expect(reopened.defaultTargetId, 'event-one');
      expect(reopened.toJson()['futurePolicy'], {'scope': 'organizer'});
      expect(
        reopened.withTarget(
          kind: HostFormTargetKind.event,
          eventId: 'event-one',
        ),
        same(reopened),
      );
      expect(reopened.copyWith(title: 'Updated').defaultTargetId, 'event-one');
      final reset = reopened.withTarget(kind: HostFormTargetKind.organizer);
      expect(reset.defaultTargetKind, HostFormTargetKind.organizer);
      expect(reset.defaultTargetId, isNull);
      expect(
        () => reusable.withTarget(kind: HostFormTargetKind.event),
        throwsArgumentError,
      );

      final legacyCampaign = HostFormDefinition.fromMap(const {
        'defaultTargetKind': 'campaign',
        'defaultTargetId': 'campaign-one',
      });
      expect(
        legacyCampaign.copyWith(title: 'Edited').defaultTargetId,
        'campaign-one',
      );
    },
  );

  test(
    'picker pages preserve a linked event until absence is authoritative',
    () async {
      final cursors = <String?>[];
      final controller = HostFormTargetController(
        organizerId: 'org',
        accountId: 'host-one',
        currentAccountId: () => 'host-one',
        loadPage: ({required organizerId, cursor}) async {
          expect(organizerId, 'org');
          cursors.add(cursor);
          return cursor == null
              ? HostOfferEventTargetPage([_event('event-one')], 'next')
              : HostOfferEventTargetPage([_event('event-two')], null);
        },
      );
      addTearDown(controller.dispose);
      await controller.refresh();
      expect(controller.events.map((event) => event.eventId), ['event-one']);
      expect(controller.bindingUnavailable('old-bound-event'), isFalse);
      await controller.loadMore();
      expect(cursors, [null, 'next']);
      expect(controller.event('event-two')?.name, 'Event event-two');
      expect(controller.bindingUnavailable('old-bound-event'), isTrue);
    },
  );

  test('late old-account targets cannot appear or become selectable', () async {
    var accountId = 'host-one';
    final latePage = Completer<HostOfferEventTargetPage>();
    final controller = HostFormTargetController(
      organizerId: 'org',
      accountId: 'host-one',
      currentAccountId: () => accountId,
      loadPage: ({required organizerId, cursor}) => latePage.future,
    );
    addTearDown(controller.dispose);
    final load = controller.refresh();
    accountId = 'host-two';
    latePage.complete(HostOfferEventTargetPage([_event('old-event')], null));
    await load;
    expect(controller.events, isEmpty);
    expect(controller.isCurrentAccount, isFalse);
    expect(controller.event('old-event'), isNull);
  });

  test(
    'failed manager read shows error and retry discards stale page',
    () async {
      var fail = false;
      final controller = HostFormTargetController(
        organizerId: 'org',
        accountId: 'host-one',
        currentAccountId: () => 'host-one',
        loadPage: ({required organizerId, cursor}) async {
          if (fail) throw StateError('Manager read failed');
          return HostOfferEventTargetPage([_event('event-one')], null);
        },
      );
      addTearDown(controller.dispose);
      await controller.refresh();
      fail = true;
      await controller.refresh();
      expect(controller.events, isEmpty);
      expect(controller.hasLoadFailure, isTrue);
      fail = false;
      await controller.refresh();
      expect(controller.hasLoadFailure, isFalse);
      expect(controller.event('event-one'), isNotNull);
    },
  );

  test(
    'repeating target cursor fails closed without duplicate pagination',
    () async {
      final controller = HostFormTargetController(
        organizerId: 'org',
        accountId: 'host-one',
        currentAccountId: () => 'host-one',
        loadPage: ({required organizerId, cursor}) async => cursor == null
            ? HostOfferEventTargetPage([_event('event-one')], 'repeat')
            : HostOfferEventTargetPage([_event('event-two')], 'repeat'),
      );
      addTearDown(controller.dispose);
      await controller.refresh();
      await controller.loadMore();
      expect(controller.hasLoadFailure, isTrue);
      expect(controller.events.map((event) => event.eventId), ['event-one']);
    },
  );
}

HostOfferEventTarget _event(String id) => HostOfferEventTarget(
  eventId: id,
  name: 'Event $id',
  startTime: DateTime(2026, 12),
  timezone: 'Asia/Kolkata',
  publicationState: 'private',
  setupRevision: 1,
);

class _Auth extends Fake implements FirebaseAuth {
  _Auth(this.uid);
  String? uid;
  @override
  User? get currentUser => uid == null ? null : _User(uid!);
}

class _User extends Fake implements User {
  _User(this.uid);
  @override
  final String uid;
}

class _TargetRepository extends Fake implements HostFormsRepository {
  int saves = 0;
  int reads = 0;
  HostFormDefinition? saved;
  Completer<void>? pendingSave;

  @override
  Future<HostFormEditor> getEditor({
    required String organizerId,
    required String formId,
  }) async {
    reads++;
    return HostFormEditor(
      form: HostFormSummary.fromMap(_summary),
      definition: HostFormDefinition.fromMap(_definition),
      validationIssues: const [],
    );
  }

  @override
  Future<HostFormEditor> updateDraft({
    required String organizerId,
    required String formId,
    required int expectedRevision,
    required HostFormDefinition definition,
  }) async {
    saves++;
    saved = definition;
    if (pendingSave case final pending?) await pending.future;
    return HostFormEditor(
      form: HostFormSummary.fromMap(_summary),
      definition: definition,
      validationIssues: const [],
    );
  }
}

const _definition = <String, Object?>{
  'title': 'Community intake',
  'description': null,
  'purpose': 'application',
  'identityPolicy': 'phoneVerified',
  'defaultTargetKind': 'organizer',
  'defaultTargetId': null,
  'sections': <Object?>[],
  'logicRules': <Object?>[],
  'appearance': {'preset': 'minimal'},
  'availability': <String, Object?>{},
  'consent': {
    'consentCopy': 'I consent.',
    'consentVersion': 'v1',
    'retentionCopy': 'Retained for this purpose.',
  },
  'completion': {'title': 'Thanks', 'actionKind': 'none'},
};

const _summary = <String, Object?>{
  'organizerId': 'org',
  'formId': 'form',
  'title': 'Community intake',
  'description': null,
  'purpose': 'application',
  'status': 'published',
  'templateId': 'community_application',
  'publicFormId': 'public-form',
  'defaultTargetKind': 'organizer',
  'defaultTargetId': null,
  'activeVersionId': 'version-one',
  'draftRevision': 2,
  'publishedVersion': 1,
  'submittedResponseCount': 0,
  'consequences': {
    'coverage': 'exact',
    'identityPolicy': 'phoneVerified',
    'enabledAutomationActionKinds': <Object?>[],
  },
  'updatedAtMillis': 1,
  'publishedAtMillis': 1,
  'lastResponseAtMillis': null,
};
