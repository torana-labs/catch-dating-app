import 'dart:async';

import 'package:catch_consumer_app/companion/matches/companion_matches_controller.dart';
import 'package:catch_consumer_app/companion/matches/widgets/companion_matches_section.dart';
import 'package:catch_live/actions/event_contest_scores.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The guest's matches or stage turn in the companion, live.
class CompanionMatchesLiveSection extends ConsumerStatefulWidget {
  const CompanionMatchesLiveSection({
    super.key,
    required this.eventId,
    required this.turns,
    required this.now,
    required this.color,
  });

  final String eventId;

  /// Turns on a stage, not matches on courts.
  final bool turns;
  final DateTime now;
  final CatchSurfaceColor color;

  @override
  ConsumerState<CompanionMatchesLiveSection> createState() =>
      _CompanionMatchesLiveSectionState();
}

class _CompanionMatchesLiveSectionState
    extends ConsumerState<CompanionMatchesLiveSection> {
  DateTime? _asOf;

  @override
  Widget build(BuildContext context) {
    final eventId = widget.eventId;
    final matches = companionMatchesProvider(eventId, turns: widget.turns);
    final state = ref.watch(matches);
    final online = !ref.watch(isObviouslyOfflineProvider);
    if (online && state.board != null) _asOf = widget.now;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [EventContestScores.sendMutation],
      errorContext: AppErrorContext.event,
    );
    return CompanionMatchesSection(
      state: state,
      now: widget.now,
      color: widget.color,
      online: online,
      asOf: _asOf,
      busy: ref.watch(EventContestScores.sendMutation).isPending,
      onSend: (contest, scores) => unawaited(_send(contest, scores)),
      onRetry: () => ref.retryFailedReads(state.error, composition: matches),
    );
  }

  Future<void> _send(EventContest contest, List<int> scores) async {
    try {
      await EventContestScores.sendMutation.run(
        ref,
        (tx) => tx
            .get(eventContestScoresProvider(widget.eventId).notifier)
            .send(contest, scores, asHost: false),
      );
    } on Object {
      // The mutation's error shows as a notice.
    }
  }
}
