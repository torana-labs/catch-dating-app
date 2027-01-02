import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/live/assistance/event_assistance_late_join_setting_editor.dart';
import 'package:catch_host_app/live/assistance/event_assistance_late_join_setting_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_pending_settings.dart';
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_live/data/event_assistance_late_join_setting_repository.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_late_join_setting.dart';
import 'package:catch_live/domain/event_assistance_late_join_setting_result.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/event_success/event_assistance_late_join_setting_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

typedef LateJoinSettingForm =
    LiveDecisionForm<
      LateJoinSettingSession,
      LateJoinSettingChange,
      LateJoinSettingResult
    >;

void main() {
  late _Repository repository;
  late StreamController<String?> auth;
  late ProviderContainer container;
  late ProviderSubscription<AsyncValue<LateJoinSettingSession>>
  pageSubscription;
  final provider = eventAssistanceLateJoinSettingProvider(settingScope());
  setUp(() {
    repository = _Repository();
    auth = StreamController<String?>.broadcast();
    container = ProviderContainer(
      overrides: [
        uidProvider.overrideWith((ref) => auth.stream),
        eventAssistanceLateJoinSettingRepositoryProvider.overrideWith(
          (ref) => repository,
        ),
      ],
    );
    pageSubscription = container.listen(provider, (_, _) {});
  });
  tearDown(() async {
    container.dispose();
    await auth.close();
  });
  Future<void> signIn(String? uid) async {
    final expected = repository.reads.length + 1;
    auth.add(uid);
    await container.pump();
    if (uid != null) await repository.waitForReads(expected);
    await container.pump();
  }

  Future<void> complete(int index) async {
    final read = repository.reads[index];
    if (!read.result.isClosed) {
      read.result.add(settingView(groupId: read.scope.groupId));
    }
    await container.pump();
  }

  /// A newer snapshot on the open listener, as a trigger write delivers it.
  Future<void> deliver() => complete(repository.reads.length - 1);

  Future<LateJoinSettingSession> session() async {
    await signIn('host-1');
    await complete(0);
    return container.read(provider).requireValue;
  }

  LateJoinSettingResult confirmation(int index) {
    final change = repository.writes[index].change;
    return LateJoinSettingResult.fromCallableData(
      settingResponse(
        outcome: 'applied',
        operationRevision: 1,
        revision: 1,
        own: {
          ...settingRecord(preference: change.preference.toJson()),
          'updatedBy': 'host-1',
        },
        status: change.preference is LateJoinDisabled
            ? 'disabled'
            : 'configured',
        origin: 'event',
        effective: change.preference is LateJoinConfigured
            ? (change.preference as LateJoinConfigured).template.toJson()
            : null,
      ),
      expectedScope: change.snapshot.scope,
      expectedChange: change,
    );
  }

  test(
    'loading, sign-out and authentication failures remove private state',
    () async {
      expect(container.read(provider).isLoading, isTrue);
      expect(repository.reads, isEmpty);
      await session();
      await signIn(null);
      expect(container.read(provider).hasValue, isFalse);
      expect(container.read(provider).error, isA<SignInRequiredException>());
      container.read(provider.notifier).reload();
      await container.pump();
      expect(repository.reads, hasLength(1));
      auth.addError(StateError('auth unavailable'));
      await container.pump();
      expect(container.read(provider).hasValue, isFalse);
    },
  );

  test(
    'delayed old-account reads and same-UID re-entry cannot restore a prior review',
    () async {
      await signIn('host-1');
      await signIn('host-2');
      await complete(0);
      expect(container.read(provider).hasValue, isFalse);
      await complete(1);
      final old = container.read(provider).requireValue;
      await signIn(null);
      await signIn('host-2');
      expect(container.read(provider).hasValue, isFalse);
      await complete(2);
      expect(
        identical(old.account, container.read(provider).requireValue.account),
        isFalse,
      );
    },
  );

  test('event and group reads are isolated listeners; a reload keeps a healthy '
      'one and each delivery retires the previous review', () async {
    await signIn('host-1');
    container.listen(
      eventAssistanceLateJoinSettingProvider(
        settingScope(groupId: 'pace:slow'),
      ),
      (_, _) {},
    );
    await container.pump();
    await repository.waitForReads(2);
    expect(repository.reads, hasLength(2));
    await complete(0);
    final current = container.read(provider).requireValue;
    container.read(provider.notifier).reload();
    await container.pump();
    expect(repository.reads, hasLength(2));
    await complete(0);
    expect(current.isCurrent, isFalse);
    expect(container.read(provider).requireValue.isCurrent, isTrue);
    await complete(1);
  });

  test('a repository cannot substitute another group review', () async {
    await signIn('host-1');
    repository.reads.single.result.add(settingView(groupId: 'pace:slow'));
    await container.pump();
    expect(container.read(provider).hasValue, isFalse);
    expect(container.read(provider).error, isA<FormatException>());
  });

  test(
    'suggestions require an explicit choice; duplicate saves share one frozen request',
    () async {
      final review = await session();
      final editor = eventAssistanceLateJoinSettingEditorProvider(
        review.view.scope,
      );
      container.listen(editor, (_, _) {});
      final notifier = container.read(editor.notifier)..open(review);
      expect((container.read(editor) as LateJoinSettingForm).change, isNull);
      await expectLater(notifier.submit(), throwsA(isA<ValidationException>()));
      expect(repository.writes, isEmpty);
      notifier.select(LateJoinConfigured(review.view.suggested!));
      final first = notifier.submit();
      final duplicate = notifier.submit();
      expect(identical(first, duplicate), isTrue);
      notifier.select(const LateJoinDisabled());
      expect(repository.writes, hasLength(1));
      expect(
        repository.writes.single.change.preference,
        isA<LateJoinConfigured>(),
      );
      final receipt = confirmation(0);
      repository.writes[0].result.complete(receipt);
      expect(await first, same(receipt));
      await container.pump();
      expect(
        (container.read(editor) as LateJoinSettingForm).phase,
        EventAssistancePhase.saved,
      );
      expect(await notifier.submit(), same(receipt));
      expect(repository.writes, hasLength(1));
      await container.pump();
      expect(
        repository.reads,
        hasLength(1),
        reason: 'the trigger delivers the save to the open listener',
      );
      expect(container.read(provider).hasValue, isTrue);
    },
  );

  test(
    'uncertain saves retain the request and reject edits until exact retry',
    () async {
      final review = await session();
      final editor = eventAssistanceLateJoinSettingEditorProvider(
        review.view.scope,
      );
      container.listen(editor, (_, _) {});
      final notifier = container.read(editor.notifier)..open(review);
      notifier.select(const LateJoinDisabled());
      final first = notifier.submit();
      final failed = expectLater(first, throwsA(isA<StateError>()));
      repository.writes[0].result.completeError(StateError('unknown result'));
      await failed;
      expect(
        (container.read(editor) as LateJoinSettingForm).phase,
        EventAssistancePhase.retryRequired,
      );
      notifier.select(LateJoinConfigured(lateJoinTemplate()));
      final retry = notifier.retry();
      expect(repository.writes[1].change, same(repository.writes[0].change));
      repository.writes[1].result.complete(confirmation(1));
      await retry;
    },
  );

  test('a conflict requires new review, never a rebased retry', () async {
    final review = await session();
    final editor = eventAssistanceLateJoinSettingEditorProvider(
      review.view.scope,
    );
    container.listen(editor, (_, _) {});
    final notifier = container.read(editor.notifier)..open(review);
    notifier.select(const LateJoinDisabled());
    final pending = notifier.submit();
    final failed = expectLater(
      pending,
      throwsA(isA<BackendOperationException>()),
    );
    repository.writes.single.result.completeError(
      const BackendOperationException(
        code: 'aborted',
        message: 'Changed',
        context: BackendErrorContext(
          service: BackendService.functions,
          action: 'save late arrival settings',
          resource: 'eventAssistanceSettings',
        ),
      ),
    );
    await failed;
    expect(
      (container.read(editor) as LateJoinSettingForm).phase,
      EventAssistancePhase.refreshRequired,
    );
    await expectLater(notifier.submit(), throwsA(isA<ValidationException>()));
    expect(repository.writes, hasLength(1));
  });

  test(
    'an account change revokes the prior decision even when its save completes',
    () async {
      final review = await session();
      final editor = eventAssistanceLateJoinSettingEditorProvider(
        review.view.scope,
      );
      container.listen(editor, (_, _) {});
      final notifier = container.read(editor.notifier)..open(review);
      notifier.select(const LateJoinDisabled());
      final pending = notifier.submit();
      final failed = expectLater(
        pending,
        throwsA(isA<BackendOperationException>()),
      );
      await signIn(null);
      await signIn('host-1');
      expect(container.read(editor), isA<LiveDecisionIdle>());
      repository.writes.single.result.complete(confirmation(0));
      await failed;
      await complete(1);
      expect(container.read(editor), isA<LiveDecisionIdle>());
      await expectLater(
        notifier.submit(),
        throwsA(isA<BackendOperationException>()),
      );
      expect(repository.writes, hasLength(1));
    },
  );
  test(
    'a retired settings page cannot authorize a new choice or save',
    () async {
      final review = await session();
      final editor = eventAssistanceLateJoinSettingEditorProvider(
        review.view.scope,
      );
      final sub = container.listen(editor, (_, _) {});
      addTearDown(sub.close);
      final notifier = container.read(editor.notifier)..open(review);
      notifier.select(const LateJoinDisabled());
      await deliver();
      expect(review.isCurrent, isFalse);
      expect(
        (container.read(editor) as LateJoinSettingForm).canSubmit,
        isFalse,
      );
      await expectLater(notifier.submit(), throwsA(isA<ValidationException>()));
      expect(() => notifier.open(review), throwsA(isA<ValidationException>()));
      expect(repository.writes, isEmpty);
    },
  );

  test(
    'a hidden pending save survives page replacement and confirms the same command',
    () async {
      final review = await session();
      final editor = eventAssistanceLateJoinSettingEditorProvider(
        review.view.scope,
      );
      var sub = container.listen(editor, (_, _) {});
      final notifier = container.read(editor.notifier)..open(review);
      notifier.select(const LateJoinDisabled());
      final first = notifier.submit();
      final failure = expectLater(first, throwsA(isA<NetworkException>()));
      final original = repository.writes.single.change;
      sub.close();
      await container.pump();
      repository.writes.single.result.completeError(
        const NetworkException('unavailable', 'Lost reply'),
      );
      await failure;
      expect(container.read(eventAssistancePendingSettingsProvider), {
        review.view.scope,
      });
      await deliver();
      sub = container.listen(editor, (_, _) {});
      notifier.open(container.read(provider).requireValue);
      notifier.reload();
      expect(
        (container.read(editor) as LateJoinSettingForm).change,
        same(original),
      );
      expect(
        (container.read(editor) as LateJoinSettingForm).canReload,
        isFalse,
      );
      await expectLater(notifier.submit(), throwsA(isA<ValidationException>()));
      final retry = notifier.retry();
      expect(notifier.retry(), same(retry));
      expect(repository.writes.last.change, same(original));
      repository.writes.last.result.complete(confirmation(1));
      await retry;
      expect(container.read(eventAssistancePendingSettingsProvider), isEmpty);
      sub.close();
    },
  );

  for (final transition in ['signOut', 'sameUidReturn', 'authError']) {
    test('a detached uncertain setting cannot survive $transition', () async {
      final review = await session();
      final editor = eventAssistanceLateJoinSettingEditorProvider(
        review.view.scope,
      );
      var sub = container.listen(editor, (_, _) {});
      final notifier = container.read(editor.notifier)..open(review);
      notifier.select(const LateJoinDisabled());
      final first = notifier.submit();
      final failure = expectLater(first, throwsA(isA<NetworkException>()));
      repository.writes.single.result.completeError(
        const NetworkException('unavailable', 'Lost reply'),
      );
      await failure;
      sub.close();
      pageSubscription.close();
      await container.pump();
      if (transition == 'authError') {
        auth.addError(StateError('Auth unavailable'));
      } else {
        auth.add(null);
      }
      await container.pump();
      if (transition == 'sameUidReturn') {
        auth.add('host-1');
        await container.pump();
      }
      sub = container.listen(editor, (_, _) {});
      expect(container.read(eventAssistancePendingSettingsProvider), isEmpty);
      expect(container.read(editor), isNot(isA<LateJoinSettingForm>()));
      expect(
        () => container.read(editor.notifier).open(review),
        throwsA(isA<BackendOperationException>()),
      );
      await expectLater(
        container.read(editor.notifier).retry(),
        throwsA(isA<BackendOperationException>()),
      );
      expect(repository.writes, hasLength(1));
      sub.close();
    });
  }

  test(
    'a response from another group remains uncertain at the state owner',
    () async {
      final review = await session();
      final editor = eventAssistanceLateJoinSettingEditorProvider(
        review.view.scope,
      );
      final sub = container.listen(editor, (_, _) {});
      addTearDown(sub.close);
      final notifier = container.read(editor.notifier)..open(review);
      notifier.select(const LateJoinDisabled());
      final first = notifier.submit();
      final failure = expectLater(first, throwsFormatException);
      final other = settingView(
        groupId: 'pace:slow',
      ).prepareChange(requestId: 'other', preference: const LateJoinDisabled());
      repository.writes.single.result.complete(
        LateJoinSettingResult.fromCallableData(
          settingResponse(
            outcome: 'applied',
            operationRevision: 1,
            revision: 1,
            groupId: 'pace:slow',
            status: 'disabled',
            origin: 'group',
            own: settingRecord(
              groupId: 'pace:slow',
              preference: const LateJoinDisabled().toJson(),
            ),
          ),
          expectedScope: other.snapshot.scope,
          expectedChange: other,
        ),
      );
      await failure;
      expect((container.read(editor) as LateJoinSettingForm).canRetry, isTrue);
      final retry = notifier.retry();
      repository.writes.last.result.complete(confirmation(1));
      await retry;
    },
  );
  test(
    'a receipt naming another manager cannot acknowledge this host',
    () async {
      final review = await session();
      final editor = eventAssistanceLateJoinSettingEditorProvider(
        review.view.scope,
      );
      final sub = container.listen(editor, (_, _) {});
      addTearDown(sub.close);
      final notifier = container.read(editor.notifier)..open(review);
      notifier.select(const LateJoinDisabled());
      final first = notifier.submit();
      final failure = expectLater(first, throwsFormatException);
      final change = repository.writes.single.change;
      repository.writes.single.result.complete(
        LateJoinSettingResult.fromCallableData(
          settingResponse(
            outcome: 'applied',
            operationRevision: 1,
            revision: 1,
            status: 'disabled',
            origin: 'event',
            own: {
              ...settingRecord(preference: const LateJoinDisabled().toJson()),
              'updatedBy': 'host-2',
            },
          ),
          expectedScope: change.snapshot.scope,
          expectedChange: change,
        ),
      );
      await failure;
      expect((container.read(editor) as LateJoinSettingForm).canRetry, isTrue);
    },
  );

  test('retry from the visible error starts a new active future', () async {
    final review = await session();
    final editor = eventAssistanceLateJoinSettingEditorProvider(
      review.view.scope,
    );
    Future<LateJoinSettingResult>? retry;
    final sub = container.listen(editor, (_, next) {
      if (next is LateJoinSettingForm && next.canRetry && retry == null) {
        retry = container.read(editor.notifier).retry();
      }
    });
    addTearDown(sub.close);
    final notifier = container.read(editor.notifier)..open(review);
    notifier.select(const LateJoinDisabled());
    final first = notifier.submit();
    final failure = expectLater(first, throwsA(isA<NetworkException>()));
    repository.writes.first.result.completeError(
      const NetworkException('unavailable', 'Lost reply'),
    );
    await failure;
    expect(repository.writes, hasLength(2));
    expect(retry, isNot(same(first)));
    expect(repository.writes.last.change, same(repository.writes.first.change));
    repository.writes.last.result.complete(confirmation(1));
    await retry;
  });
}

class _Repository extends Fake
    implements EventAssistanceLateJoinSettingRepository {
  Completer<void> _changed = Completer<void>();
  Future<void> waitForReads(int count) async {
    while (reads.length < count) {
      await _changed.future.timeout(const Duration(seconds: 10));
    }
  }

  final reads =
      <
        ({
          EventAssistanceGroupScope scope,
          StreamController<LateJoinSettingView> result,
        })
      >[];
  final writes =
      <
        ({
          LateJoinSettingChange change,
          Completer<LateJoinSettingResult> result,
        })
      >[];
  @override
  Stream<LateJoinSettingView> watch(EventAssistanceGroupScope scope) {
    late final StreamController<LateJoinSettingView> result;
    result = StreamController(onCancel: () => result.close());
    reads.add((scope: scope, result: result));
    final previous = _changed;
    _changed = Completer<void>();
    previous.complete();
    return result.stream;
  }

  @override
  Future<LateJoinSettingResult> apply(LateJoinSettingChange change) {
    final result = Completer<LateJoinSettingResult>();
    writes.add((change: change, result: result));
    return result.future;
  }
}
