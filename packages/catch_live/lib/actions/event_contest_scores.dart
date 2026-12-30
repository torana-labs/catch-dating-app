import 'dart:async';
import 'dart:math';

import 'package:catch_account/account.dart';
import 'package:catch_live/data/event_contest_repository.dart';
import 'package:catch_live/data/event_contest_send_journal.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_contest_scores.g.dart';

/// Sends match scores, for the people playing and for the host. One entered
/// without a connection stays on the device and sends once there is one; the
/// state is what has not reached the server yet, oldest first.
@riverpod
class EventContestScores extends _$EventContestScores {
  static final sendMutation = Mutation<void>();
  static const _retryAfter = Duration(seconds: 30);

  Timer? _retry;

  @override
  List<EventContestUnsent> build(String eventId) {
    ref
      ..onDispose(() => _retry?.cancel())
      ..listen(isObviouslyOfflineProvider, (_, offline) {
        if (!offline) unawaited(_flush());
      })
      ..listen(uidProvider, (_, uid) => unawaited(_flush()));
    unawaited(Future(_flush));
    return const [];
  }

  /// Sends a score now, or keeps it for later when there is no connection.
  /// Anything the server refuses throws, so the screen can say why.
  Future<void> send(
    EventContest contest,
    List<int> scores, {
    required bool asHost,
  }) async {
    final uid = requireSignedInUid(ref, action: 'send a match score');
    final clock = ref.read(appClockProvider);
    final send = EventContestSend(
      id: _operationId(),
      eventId: eventId,
      contestId: contest.id,
      sideEntryIds: contest.sideEntryIds,
      scores: List.unmodifiable(scores),
      asHost: asHost,
      createdAt: clock.now(),
    );
    final journal = ref.read(eventContestSendJournalProvider);
    // A new score takes the place of one the server refused, and goes after
    // one still waiting for the same match.
    for (final earlier in state) {
      if (earlier.contestId == contest.id && earlier.refused) {
        await journal.dismissReview(uid, eventId, commandId: earlier.id);
      }
    }
    final waits = state.any(
      (earlier) => earlier.contestId == contest.id && !earlier.refused,
    );
    if (!waits && !ref.read(isObviouslyOfflineProvider)) {
      try {
        await _execute(send);
        if (ref.mounted) await _load(uid);
        return;
      } on AppException catch (error) {
        if (!error.retryable) rethrow;
      }
      if (!ref.mounted) return;
    }
    await journal.append(uid, send);
    if (ref.mounted) await _flush();
  }

  /// Forgets a score the server refused.
  Future<void> dismiss(EventContestUnsent send) async {
    final uid = requireSignedInUid(ref, action: 'dismiss a match score');
    await ref
        .read(eventContestSendJournalProvider)
        .dismissReview(uid, eventId, commandId: send.id);
    if (ref.mounted) await _load(uid);
  }

  Future<void> _flush() async {
    if (!ref.mounted) return;
    final uid = ref.read(uidProvider).value;
    if (uid == null) return;
    _retry?.cancel();
    try {
      await _load(uid);
      if (!ref.mounted || state.every((send) => send.refused)) return;
      if (!ref.read(isObviouslyOfflineProvider)) {
        await ref
            .read(eventContestSendJournalProvider)
            .flush(uid, eventId, _execute);
        if (!ref.mounted) return;
        await _load(uid);
      }
    } on Object {
      // The score stays saved; the next try below sends it.
    }
    if (ref.mounted && state.any((send) => !send.refused)) {
      _retry = ref
          .read(appClockProvider)
          .timer(_retryAfter, () => unawaited(_flush()));
    }
  }

  Future<void> _load(String uid) async {
    final sends = await ref
        .read(eventContestSendJournalProvider)
        .load(uid, scope: eventId, now: ref.read(appClockProvider).now());
    if (!ref.mounted) return;
    state = List.unmodifiable([
      for (final send in sends)
        EventContestUnsent(
          id: send.id,
          contestId: send.contestId,
          scores: send.scores,
          refused: send.refused,
        ),
    ]);
  }

  Future<void> _execute(EventContestSend send) {
    final contests = ref.read(eventContestRepositoryProvider);
    final save = send.asHost ? contests.record : contests.report;
    return save(
      eventId: send.eventId,
      contestId: send.contestId,
      sideEntryIds: send.sideEntryIds,
      scores: send.scores,
    );
  }
}

final _random = Random.secure();

String _operationId() =>
    List.generate(24, (_) => _random.nextInt(36).toRadixString(36)).join();
