import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_assignment_profiles.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_sheet.dart';
import 'package:catch_host_app/live/formats/formats_mix_body.dart';
import 'package:catch_host_app/live/formats/formats_mix_controller.dart';
import 'package:catch_host_app/live/formats/formats_mix_state.dart';
import 'package:catch_host_app/live/formats/formats_ticker.dart';
import 'package:catch_host_app/live/formats/formats_top_bar.dart';
import 'package:catch_host_app/routing/host_navigation_workspace.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/actions/formats_plan_actions.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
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
  /// Why tonight's tables could not be read to edit them.
  Object? _editError;

  @override
  DateTime? get fixedNow => widget.now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = widget.event;
    final state = ref.watch(hostFormatsMixControllerProvider(event));
    final shuffle = ref.watch(EventSuccessController.generateMicroPodsMutation);
    final reveal = ref.watch(EventSuccessController.publishGroupsMutation);
    final openers = ref.watch(HostFormatsCommands.openersMutation);
    keepNewestMutationFailure(ref, [
      EventSuccessController.generateMicroPodsMutation,
      EventSuccessController.publishGroupsMutation,
      HostFormatsCommands.openersMutation,
    ]);
    final revealError = failedMutationError(reveal);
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
            shuffling: shuffle.isPending,
            tablesError: _editError ?? failedMutationError(shuffle),
            openersError: failedMutationError(openers),
            ruleResults: switch (shuffle) {
              MutationSuccess(:final value) => value,
              _ => const [],
            },
            savingOpeners: openers.isPending,
            onShuffle: () => unawaited(_shuffle(state)),
            onOpeners: (on) => unawaited(_openers(state, on)),
            onEditTables: () => unawaited(_editTables(state)),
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
                      : revealError == null
                      ? null
                      : CatchLocalizedErrorBanner(
                          revealError,
                          context: AppErrorContext.event,
                        ),
                  primary: CatchDockAction(
                    label: hostFormatsShowLabel(l10n, state),
                    emphasis: CatchDockActionEmphasis.accent,
                    loading: reveal.isPending,
                    onPressed:
                        !state.canShow ||
                            state.countingDown ||
                            state.tables.isEmpty
                        ? null
                        : () => unawaited(_reveal(state)),
                  ),
                  secondary: CatchDockAction(
                    label: state.canShow
                        ? l10n.hostFormatsNotYet
                        : l10n.hostFormatsBackToEvent,
                    onPressed: () => hostWorkspaceBack(context),
                  ),
                ),
        ),
      ),
    );
  }

  Future<void> _shuffle(HostFormatsMixState state) async {
    final plan = state.plan;
    if (plan == null) return;
    setState(() => _editError = null);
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
      // The page says it where it was asked for.
    }
  }

  /// Opens the group editor the old console used on tonight's tables,
  /// saving through the existing group override.
  Future<void> _editTables(HostFormatsMixState state) async {
    final event = widget.event;
    setState(() => _editError = null);
    final key = eventSuccessPeerUidsKey(
      eventSuccessAssignmentParticipantUids(state.editable),
    );
    final List<PublicProfile> profiles;
    try {
      // provider-graph: ownership-widget-async:_HostFormatsMixScreenState._editTables:await:eventSuccessAssignmentPeerProfilesProvider.future watch CAT156 -- Reads the guests' names once to open the editor. Their provider owns the read; the screen keeps only why the editor did not open, said on the board until the next try.
      profiles = key.isEmpty
          ? const <PublicProfile>[]
          : await ref.read(
              eventSuccessAssignmentPeerProfilesProvider(key).future,
            );
    } on Object catch (error) {
      if (mounted) setState(() => _editError = error);
      return;
    }
    if (!mounted) return;
    var open = true;
    await showCatchBottomSheet<void>(
      context: context,
      builder: (_) => EventSuccessGroupOverrideSheet(
        assignments: state.editable,
        participantProfiles: profiles,
        // The sheet says why it failed; once it is gone, the board does.
        onOverride: (rounds) => _saidHere(
          () => !open,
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
      ),
    );
    open = false;
  }

  /// Runs [save], and keeps why it failed for this page when [closed].
  Future<void> _saidHere(bool Function() closed, Future<void> save) async {
    try {
      await save;
    } on Object catch (error) {
      if (mounted && closed()) setState(() => _editError = error);
      rethrow;
    }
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
      // The page says it where it was asked for.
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
      // The page says it where it was asked for.
    }
  }
}
