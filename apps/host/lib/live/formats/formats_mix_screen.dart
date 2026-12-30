import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_assignment_profiles.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_sheet.dart';
import 'package:catch_host_app/live/formats/formats_mix_body.dart';
import 'package:catch_host_app/live/formats/formats_mix_controller.dart';
import 'package:catch_host_app/live/formats/formats_mix_state.dart';
import 'package:catch_host_app/live/formats/formats_ticker.dart';
import 'package:catch_host_app/live/formats/formats_top_bar.dart';
import 'package:catch_host_app/live/live_tools_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/actions/formats_plan_actions.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Mixing the quiz teams at half-time, on the night theme, with the reveal
/// in an accent dock.
///
/// It watches [hostFormatsMixControllerProvider]. Shuffle again and Edit
/// groups change a draft only the host sees; the dock shows it to guests and,
/// for tables mixed during the night, counts down while phones do. The
/// first-hello switch is the guide's plan save. Not yet goes back.
class HostFormatsMixScreen extends ConsumerStatefulWidget {
  const HostFormatsMixScreen({super.key, required this.event, this.now});

  final Event event;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  @override
  ConsumerState<HostFormatsMixScreen> createState() =>
      _HostFormatsMixScreenState();
}

class _HostFormatsMixScreenState extends ConsumerState<HostFormatsMixScreen>
    with HostFormatsTicker<HostFormatsMixScreen> {
  @override
  DateTime? get fixedNow => widget.now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = widget.event;
    final state = ref.watch(hostFormatsMixControllerProvider(event));
    final shuffle = ref.watch(EventSuccessController.generateMicroPodsMutation);
    final shuffling = shuffle.isPending;
    final revealing = ref
        .watch(EventSuccessController.publishGroupsMutation)
        .isPending;
    final savingOpeners = ref
        .watch(HostFormatsCommands.openersMutation)
        .isPending;
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        EventSuccessController.generateMicroPodsMutation,
        EventSuccessController.publishGroupsMutation,
        HostFormatsCommands.openersMutation,
        EventSuccessController.overrideGroupAssignmentsMutation,
      ],
      errorContext: AppErrorContext.event,
    );
    final running = state.status == HostFormatsMixStatus.running;
    final seconds = state.countdownSeconds;
    return CatchRoot(
      theme: CatchThemeMode.night,
      format: CatchFormat.games,
      child: Builder(
        builder: (context) => CatchScreen(
          key: const ValueKey<String>('host-formats-mix-screen'),
          topBar: hostFormatsLiveTopBar(context, event: event, now: now),
          body: HostFormatsMixBody(
            state: state,
            shuffling: shuffling,
            ruleResults: switch (shuffle) {
              MutationSuccess(:final value) => value,
              _ => const [],
            },
            savingOpeners: savingOpeners,
            onShuffle: () => unawaited(_shuffle(state)),
            onOpeners: (on) => unawaited(_openers(state, on)),
            onEditTables: () => unawaited(_editTables(state)),
            onChooseFormat: () => openHostLivePlanEditor(context, event),
            onRetry: () => ref.retryFailedReads(
              state.error,
              composition: hostFormatsMixControllerProvider(event),
            ),
          ),
          dock: !running
              ? null
              : CatchDock(
                  header: state.countingDown && seconds > 0
                      ? CatchCountdownIndicator(
                          seconds: seconds,
                          label: l10n.hostFormatsRevealCounting,
                        )
                      : null,
                  primary: CatchDockAction(
                    label: hostFormatsShowLabel(l10n, state),
                    emphasis: CatchDockActionEmphasis.accent,
                    loading: revealing,
                    onPressed:
                        !state.canShow ||
                            state.countingDown ||
                            state.tables.isEmpty ||
                            revealing
                        ? null
                        : () => unawaited(_reveal(state)),
                  ),
                  secondary: CatchDockAction(
                    label: l10n.hostFormatsNotYet,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
        ),
      ),
    );
  }

  Future<void> _shuffle(HostFormatsMixState state) async {
    final plan = state.plan;
    if (plan == null) return;
    try {
      await EventSuccessController.generateMicroPodsMutation.run(
        ref,
        (tx) => tx
            .get(eventSuccessControllerProvider.notifier)
            .generateMicroPods(
              eventId: widget.event.id,
              expectedRevision: plan.liveControlRevision,
            ),
      );
    } on Object {
      // The mutation's error shows as a notice.
    }
  }

  /// Opens the group editor the old console used on tonight's tables,
  /// saving through the existing group override.
  Future<void> _editTables(HostFormatsMixState state) async {
    final event = widget.event;
    final key = eventSuccessPeerUidsKey(
      eventSuccessAssignmentParticipantUids(state.editable),
    );
    final List<PublicProfile> profiles;
    try {
      profiles = key.isEmpty
          ? const <PublicProfile>[]
          : await ref.read(
              eventSuccessAssignmentPeerProfilesProvider(key).future,
            );
    } on Object catch (error) {
      if (mounted) showCatchNoticeError(context, error);
      return;
    }
    if (!mounted) return;
    await showCatchBottomSheet<void>(
      context: context,
      builder: (_) => EventSuccessGroupOverrideSheet(
        assignments: state.editable,
        participantProfiles: profiles,
        onOverride: (rounds) =>
            EventSuccessController.overrideGroupAssignmentsMutation.run(
              ref,
              (tx) => tx
                  .get(eventSuccessControllerProvider.notifier)
                  .overrideGroupAssignments(
                    eventId: event.id,
                    expectedRevision: state.plan!.liveControlRevision,
                    rounds: rounds,
                  ),
            ),
      ),
    );
  }

  Future<void> _reveal(HostFormatsMixState state) async {
    final plan = state.plan;
    if (plan == null) return;
    try {
      await EventSuccessController.publishGroupsMutation.run(ref, (tx) {
        final controller = tx.get(eventSuccessControllerProvider.notifier);
        return state.countsDown
            ? controller.revealGroups(
                eventId: widget.event.id,
                roundIndex: state.revealRoundIndex,
                expectedRevision: plan.liveControlRevision,
                publish: state.waiting,
              )
            : controller.publishGroups(
                eventId: widget.event.id,
                expectedRevision: plan.liveControlRevision,
              );
      });
    } on Object {
      // The mutation's error shows as a notice.
    }
  }

  Future<void> _openers(HostFormatsMixState state, bool on) async {
    final plan = state.plan;
    if (plan == null) return;
    try {
      await HostFormatsCommands.openersMutation.run(
        ref,
        (tx) => tx
            .get(hostFormatsCommandsProvider.notifier)
            .setOpeners(plan, on: on),
      );
    } on Object {
      // The mutation's error shows as a notice.
    }
  }
}
