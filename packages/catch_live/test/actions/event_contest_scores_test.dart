import 'package:catch_account/account.dart';
import 'package:catch_live/actions/event_contest_scores.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_live/data/event_contest_send_journal.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Contests extends Fake implements EventContestRepository {
  final calls = <String>[];
  AppException? error;

  @override
  Future<void> record({
    required String eventId,
    required String contestId,
    required List<String> sideEntryIds,
    required List<int> scores,
  }) => _send('record', sideEntryIds, scores);

  @override
  Future<void> report({
    required String eventId,
    required String contestId,
    required List<String> sideEntryIds,
    required List<int> scores,
  }) => _send('report', sideEntryIds, scores);

  Future<void> _send(
    String action,
    List<String> sides,
    List<int> scores,
  ) async {
    calls.add('$action ${sides.join(' v ')} ${scores.join('-')}');
    if (error case final error?) throw error;
  }
}

void main() {
  late _Contests contests;
  late MemoryCommandJournalStorage storage;
  late bool offline;
  final match = matchBoard().onNow.first;
  final scores = eventContestScoresProvider('event-1');

  setUp(() {
    contests = _Contests();
    storage = MemoryCommandJournalStorage();
    offline = false;
  });

  Future<ProviderContainer> open() async {
    final container = ProviderContainer.test(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        isObviouslyOfflineProvider.overrideWith((ref) => offline),
        eventContestRepositoryProvider.overrideWithValue(contests),
        eventContestSendJournalProvider.overrideWithValue(
          createEventContestSendJournal(
            storage: () async => storage,
            currentAccountId: () => 'host-1',
          ),
        ),
      ],
    );
    container.listen(uidProvider, (_, _) {});
    await container.read(uidProvider.future);
    container.listen(scores, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  test('a score goes straight out, as the host or as one side', () async {
    final container = await open();
    final notifier = container.read(scores.notifier);
    await notifier.send(match, [11, 6], asHost: true);
    await notifier.send(match, [11, 6], asHost: false);
    expect(contests.calls, [
      'record lob v feet 11-6',
      'report lob v feet 11-6',
    ]);
    expect(container.read(scores), isEmpty);
  });

  test('offline it stays on the device and sends once back', () async {
    offline = true;
    final container = await open();
    await container.read(scores.notifier).send(match, [11, 6], asHost: true);
    expect(contests.calls, isEmpty);
    expect(container.read(scores).single.scores, [11, 6]);

    offline = false;
    container.invalidate(isObviouslyOfflineProvider);
    await pumpEventQueue();
    expect(contests.calls, ['record lob v feet 11-6']);
    expect(container.read(scores), isEmpty);
  });

  test('one left over from last time sends when the event opens', () async {
    offline = true;
    final before = await open();
    await before.read(scores.notifier).send(match, [11, 6], asHost: false);
    before.dispose();

    offline = false;
    final after = await open();
    expect(contests.calls, ['report lob v feet 11-6']);
    expect(after.read(scores), isEmpty);
  });

  test(
    'a refusal says why, and one refused later waits for the host',
    () async {
      final container = await open();
      final notifier = container.read(scores.notifier);
      contests.error = const ValidationException('This score is final.');
      await expectLater(
        notifier.send(match, [11, 6], asHost: true),
        throwsA(isA<ValidationException>()),
      );
      expect(container.read(scores), isEmpty);

      offline = true;
      container.invalidate(isObviouslyOfflineProvider);
      await notifier.send(match, [11, 6], asHost: true);
      offline = false;
      container.invalidate(isObviouslyOfflineProvider);
      await pumpEventQueue();
      final refused = container.read(scores).single;
      expect(refused.refused, isTrue);

      await notifier.dismiss(refused);
      expect(container.read(scores), isEmpty);
    },
  );
}
