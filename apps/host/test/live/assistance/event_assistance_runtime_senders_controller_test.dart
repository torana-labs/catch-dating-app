import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_editor.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_runtime_senders.dart';
import 'package:catch_live/data/event_assistance_runtime_repository.dart';
import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_live/domain/event_assistance_runtime_scope.dart';
import 'package:catch_live/domain/event_assistance_runtime_setting.dart';
import 'package:catch_test_support/event_success/event_assistance_runtime_sender_fixtures.dart'
    as fixtures;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

AssistanceRuntimeView _page({String? sourceHash}) {
  final f = fixtures.fixture();
  final raw = (f['initial']! as Map).cast<String, Object?>();
  final view = (raw['view']! as Map).cast<String, Object?>();
  if (sourceHash != null) view['sourceHash'] = sourceHash;
  return AssistanceRuntimeView.fromJson(
    view,
    expectedScope: fixtures.fixtureScope(f),
  );
}

/// The automation as its listener delivers it: no sender choices.
AssistanceRuntimeView _listened() {
  final f = fixtures.fixture();
  final view = ((f['initial']! as Map)['view']! as Map).cast<String, Object?>()
    ..remove('senderSetup');
  return AssistanceRuntimeView.fromJson(
    view,
    expectedScope: fixtures.fixtureScope(f),
  );
}

void main() {
  late _Repository repository;
  late StreamController<String?> auth;
  late ProviderContainer container;
  late AssistanceRuntimeSession review;
  final scope = fixtures.readFixture(fixtures.fixture()).scope;
  final pageProvider = eventAssistanceRuntimeProvider(scope);
  AssistanceRuntimeSenderDirectory directory() =>
      container.read(eventAssistanceRuntimeSendersProvider(review));
  setUp(() async {
    repository = _Repository();
    auth = StreamController.broadcast();
    container = ProviderContainer(
      overrides: [
        uidProvider.overrideWith((ref) => auth.stream),
        eventAssistanceRuntimeRepositoryProvider.overrideWith(
          (ref) => repository,
        ),
      ],
    );
    final loaded = Completer<AssistanceRuntimeSession>();
    container.listen(pageProvider, (_, next) {
      if (!loaded.isCompleted && !next.isLoading) {
        if (next.hasError) {
          loaded.completeError(next.error!, next.stackTrace);
        } else if (next.asData case final data?) {
          loaded.complete(data.value);
        }
      }
    });
    auth.add('host-1');
    await container.pump();
    await container.pump();
    review = await loaded.future.timeout(const Duration(seconds: 10));
    container.listen(eventAssistanceRuntimeSendersProvider(review), (_, _) {});
    expect(directory().loading, isTrue);
    expect(directory().isCurrent, isFalse);
    await container.pump();
    expect(repository.cursors.single, isEmpty);
  });
  Future<void> answer(AssistanceRuntimeView page) async {
    repository.pages.single.complete(page);
    await container.pump();
    await container.pump();
  }

  tearDown(() async {
    container.dispose();
    await auth.close();
  });

  test(
    'the listened automation reads its senders and saves as shown',
    () async {
      await answer(_page());
      expect(review.view.senderSetup, isNull);
      expect(directory().loading, isFalse);
      expect(directory().isCurrent, isTrue);
      expect(directory().choices, hasLength(3));
      expect(() => directory().choices.clear(), throwsUnsupportedError);
      final editor = eventAssistanceRuntimeEditorProvider(scope);
      container.listen(editor, (_, _) {});
      container.read(editor.notifier)
        ..open(review)
        ..select(
          AssistanceRuntimeConfigure(
            fixtures.fixtureConfiguration(fixtures.fixture()),
          ),
          senders: directory(),
        );
      final form = container.read(editor) as AssistanceRuntimeForm;
      expect(form.canSubmit, isTrue);
      expect(form.change!.senders, directory().choices);
    },
  );
  for (final fault in ['source', 'permission']) {
    test('a $fault change clears the senders and requires a reload', () async {
      final old = directory();
      if (fault == 'permission') {
        repository.pages.single.completeError(StateError('Read denied'));
        await container.pump();
        await container.pump();
      } else {
        await answer(_page(sourceHash: 'f' * 64));
      }
      expect(directory().needsRefresh, isTrue);
      expect(directory().choices, isEmpty);
      expect(old.isCurrent, isFalse);
    });
  }
  for (final transition in ['delivery', 'signOut', 'sameUidReturn']) {
    test('$transition retires the directory and ignores a late page', () async {
      final old = directory();
      if (transition == 'delivery') {
        repository.listeners.last.add(_listened());
      } else {
        auth.add(null);
      }
      await container.pump();
      if (transition == 'sameUidReturn') {
        auth.add('host-1');
        await container.pump();
      }
      await answer(_page());
      expect(old.isCurrent, isFalse);
      expect(directory().choices, isEmpty);
      expect(directory().needsRefresh, isTrue);
    });
  }
}

class _Repository extends Fake implements EventAssistanceRuntimeRepository {
  final pages = <Completer<AssistanceRuntimeView>>[];
  final cursors = <Map<AssistanceMessageRoute, String>>[];
  final listeners = <StreamController<AssistanceRuntimeView>>[];
  @override
  Stream<AssistanceRuntimeView> watch(EventAssistanceRuntimeScope scope) {
    late final StreamController<AssistanceRuntimeView> listener;
    listener = StreamController(onCancel: () => listener.close());
    listeners.add(listener);
    listener.add(_listened());
    return listener.stream;
  }

  @override
  Future<AssistanceRuntimeView> fetchSenderPage(
    EventAssistanceRuntimeScope scope, {
    required Map<AssistanceMessageRoute, String> cursors,
  }) {
    this.cursors.add(cursors);
    final page = Completer<AssistanceRuntimeView>();
    pages.add(page);
    return page.future;
  }
}
