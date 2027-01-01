import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_awaited_body.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

var _sessionBuilds = 0;
var _keyedAttempts = 0;

final _session = StreamProvider<String>((ref) {
  _sessionBuilds += 1;
  return Stream.value('uid-a');
});

final _keyedRead = StreamProvider.autoDispose.family<int, String>((ref, key) {
  _keyedAttempts += 1;
  return _keyedAttempts == 1
      ? Stream.error(StateError('unavailable'))
      : Stream.value(7);
});

// Shaped like the app's view models: it keys a read from data it loaded and
// passes that read's error through as a value.
final _composition = Provider.autoDispose<AsyncValue<int>>((ref) {
  final uid = ref.watch(_session);
  if (!uid.hasValue) return const AsyncLoading();
  return ref.watch(_keyedRead('key-from-${uid.requireValue}'));
});

void main() {
  setUp(() {
    _sessionBuilds = 0;
    _keyedAttempts = 0;
  });

  test('records the keyed read that failed, and only that read', () async {
    final container = ProviderContainer(
      observers: [FailedReadRecorder()],
      retry: (_, _) => null,
    );
    addTearDown(container.dispose);
    final subscription = container.listen(_composition, (_, _) {});
    addTearDown(subscription.close);

    Future<void> settle() async {
      await flushTestEventQueue();
      await container.pump();
    }

    await settle();
    final error = subscription.read().error!;
    expect(readsThatFailedWith(error), [_keyedRead('key-from-uid-a')]);

    container.invalidate(_composition);
    await settle();
    expect(
      subscription.read().hasError,
      isTrue,
      reason: 'rebuilding the composition re-reads the cached failure',
    );

    readsThatFailedWith(error).forEach(container.invalidate);
    await settle();
    expect(subscription.read().value, 7);
    expect(_keyedAttempts, 2);
    expect(_sessionBuilds, 1);
  });

  group('failures no screen explains', () {
    /// Reads something that fails with [failure], and tells [use] what the
    /// frame hears about it.
    void reading(
      Object failure,
      void Function(
        ProviderContainer container,
        List<Object> Function() reported,
        void Function() mend,
      )
      use,
    ) => fakeAsync((async) {
      Object? current = failure;
      final read = StreamProvider<int>(
        (ref) => switch (current) {
          final error? => Stream.error(error),
          null => Stream.value(7),
        },
      );
      final container = ProviderContainer.test(
        observers: [FailedReadRecorder()],
        retry: (_, _) => null,
      )..listen(read, (_, _) {});
      async.flushMicrotasks();
      use(container, () {
        async.elapse(const Duration(seconds: 1));
        return container.read(unexplainedFailuresProvider);
      }, () => current = null);
    });

    test('are reported, and a retry that works clears them', () {
      final failure = StateError('unavailable');
      reading(failure, (container, reported, mend) {
        expect(container.read(unexplainedFailuresProvider), isEmpty);
        expect(reported(), [failure]);
        mend();
        container.read(unexplainedFailuresProvider.notifier).retry();
        expect(reported(), isEmpty);
      });
    });

    test('are taken back as soon as the read is tried again', () {
      fakeAsync((async) {
        var answer = Stream<int>.error(StateError('unavailable'));
        final read = StreamProvider<int>((ref) => answer);
        final container = ProviderContainer.test(
          observers: [FailedReadRecorder()],
          retry: (_, _) => null,
        )..listen(read, (_, _) {});
        async.elapse(const Duration(seconds: 1));
        expect(container.read(unexplainedFailuresProvider), hasLength(1));
        answer = const Stream.empty();
        container.read(unexplainedFailuresProvider.notifier).retry();
        async.elapse(const Duration(milliseconds: 1));
        expect(container.read(unexplainedFailuresProvider), isEmpty);
      });
    });

    test('are not reported once a screen puts them into words', () {
      final failure = StateError('unavailable');
      reading(failure, (container, reported, mend) {
        appErrorMessage(failure, l10n: AppLocalizationsEn());
        expect(reported(), isEmpty);
      });
    });

    test('leave out finding nothing', () {
      reading(const DocumentNotFoundException('event'), (_, reported, _) {
        expect(reported(), isEmpty);
      });
    });

    test('leave out nobody being signed in', () {
      reading(const SignInRequiredException('see your plans'), (
        _,
        reported,
        _,
      ) {
        expect(reported(), isEmpty);
      });
    });
  });

  testWidgets(
    'an awaited body waits, then says a failure or a missing record',
    (tester) async {
      Future<void> show(List<AsyncValue<Object?>> reads) => tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(body: CatchAwaitedBody(reads)),
          ),
        ),
      );
      await show([const AsyncData(1), const AsyncLoading<int>()]);
      expect(find.byType(CatchLoadingIndicator), findsOneWidget);

      await show([
        const AsyncLoading<int>(),
        AsyncError<int>(StateError('unavailable'), StackTrace.empty),
      ]);
      expect(find.byType(CatchLocalizedErrorState), findsOneWidget);

      await show([const AsyncData<int?>(null)]);
      expect(find.byType(CatchLocalizedErrorState), findsOneWidget);
    },
  );

  test('a failure Expando cannot key has no recorded read', () {
    expect(readsThatFailedWith('permission-denied'), isEmpty);
    expect(readsThatFailedWith(404), isEmpty);
  });

  testWidgets('a screen Retry re-runs the failed read and recovers', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        observers: [FailedReadRecorder()],
        retry: (_, _) => null,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => switch (ref.watch(_composition)) {
              AsyncData(:final value) => Text('Loaded $value'),
              AsyncError(:final error) => TextButton(
                onPressed: () =>
                    ref.retryFailedReads(error, composition: _composition),
                child: const Text('Retry'),
              ),
              _ => const Text('Loading'),
            },
          ),
        ),
      ),
    );
    await pumpUntilFound(tester, find.text('Retry'));

    await tester.tap(find.text('Retry'));
    await pumpUntilFound(tester, find.text('Loaded 7'));

    expect(find.text('Loaded 7'), findsOneWidget);
    expect(_sessionBuilds, 1);
  });
}
