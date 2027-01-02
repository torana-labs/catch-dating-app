import 'dart:async';

import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/formats/formats_courts_controller.dart';
import 'package:catch_host_app/live/formats/formats_courts_setup_body.dart';
import 'package:catch_host_app/live/formats/formats_courts_setup_state.dart';
import 'package:catch_host_app/live/formats/formats_rules_screen.dart';
import 'package:catch_host_app/live/formats/formats_top_bar.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/actions/event_success_controller.dart';
import 'package:catch_live/actions/formats_plan_actions.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Setting up court rotations, on the day theme: courts, minutes a game,
/// what matters most and the grouping rules, with Save rotations and
/// Preview round 1 in the dock.
///
/// It keeps the host's unsaved draft. Save rotations writes it as the
/// plan's structure through the guide's plan save; Preview round 1 saves
/// a changed draft first, then makes the rotations with the existing
/// `generateEventSuccessRotations`, fenced by the live-control revision.
class HostFormatsCourtsSetupScreen extends ConsumerStatefulWidget {
  const HostFormatsCourtsSetupScreen({super.key, required this.event});

  final Event event;

  @override
  ConsumerState<HostFormatsCourtsSetupScreen> createState() =>
      _HostFormatsCourtsSetupScreenState();
}

class _HostFormatsCourtsSetupScreenState
    extends ConsumerState<HostFormatsCourtsSetupScreen> {
  HostFormatsCourtsDraft? _draft;

  /// Preview was pressed: it saves first, then makes the rotations.
  bool _previewing = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final event = widget.event;
    final state = ref.watch(hostFormatsCourtsSetupControllerProvider(event));
    keepNewestMutationFailure(ref, [
      HostFormatsCommands.saveCourtsMutation,
      EventSuccessController.generateGuidedRotationsMutation,
    ]);
    final save = ref.watch(HostFormatsCommands.saveCourtsMutation);
    final rotations = ref.watch(
      EventSuccessController.generateGuidedRotationsMutation,
    );
    final error = failedMutationError(save) ?? failedMutationError(rotations);
    final draft = _draft ?? state.saved;
    final dirty = draft != state.saved;
    final ready =
        state.status == HostFormatsCourtsSetupStatus.ready &&
        state.plan?.status != EventSuccessPlanStatus.complete;
    final preview = CatchDockAction(
      label: l10n.hostFormatsPreviewFirstRound,
      loading: _previewing,
      onPressed: () {
        if (save.isPending || _previewing) return;
        setState(() => _previewing = true);
        unawaited(
          _preview(state, draft, dirty: dirty).whenComplete(() {
            if (mounted) setState(() => _previewing = false);
          }),
        );
      },
    );
    return CatchRoot(
      format: CatchFormat.courts,
      child: CatchScreen(
        key: const ValueKey<String>('host-formats-courts-setup-screen'),
        topBar: hostFormatsToolTopBar(
          context,
          event: event,
          title: l10n.hostFormatsCourtsSetupTitle,
        ),
        body: HostFormatsCourtsSetupBody(
          state: state,
          draft: draft,
          ruleResults: switch (rotations) {
            MutationSuccess(:final value) => value,
            _ => const [],
          },
          onDraft: (next) => setState(() => _draft = next),
          onRules: () => unawaited(
            Navigator.of(context).push(
              // page-route: in-place -- takes the live event and its callbacks;
              // it gets a named route once it loads the event by id.
              MaterialPageRoute<void>(
                builder: (_) => HostFormatsRulesScreen(event: event),
              ),
            ),
          ),
          onRetry: () => ref.retryFailedReads(
            state.error,
            composition: hostFormatsCourtsSetupControllerProvider(event),
          ),
        ),
        dock: !ready
            ? null
            : CatchDock(
                header: error == null
                    ? null
                    : CatchLocalizedErrorBanner(
                        error,
                        context: AppErrorContext.event,
                      ),
                primary: !state.editable
                    ? preview
                    : CatchDockAction(
                        label: l10n.hostFormatsSaveRotations,
                        loading: save.isPending && !_previewing,
                        onPressed: dirty
                            ? () {
                                if (save.isPending || _previewing) return;
                                unawaited(_save(state, draft));
                              }
                            : null,
                      ),
                secondary: state.editable ? preview : null,
              ),
      ),
    );
  }

  Future<bool> _save(
    HostFormatsCourtsSetupState state,
    HostFormatsCourtsDraft draft,
  ) async {
    final plan = state.plan;
    if (plan == null) return false;
    final saved = context.l10n.hostFormatsRotationsSaved;
    try {
      await HostFormatsCommands.saveCourtsMutation.run(
        ref,
        (tx) => tx
            .get(hostFormatsCommandsProvider.notifier)
            .saveCourts(
              plan,
              hostFormatsCourtsStructure(plan.structureConfig, draft),
            ),
      );
    } on Object {
      // It is said over the buttons.
      return false;
    }
    if (!mounted) return false;
    setState(() => _draft = null);
    showCatchNotice(context, saved);
    return true;
  }

  Future<void> _preview(
    HostFormatsCourtsSetupState state,
    HostFormatsCourtsDraft draft, {
    required bool dirty,
  }) async {
    if (dirty && !await _save(state, draft)) return;
    if (!mounted) return;
    final plan = ref
        .read(hostFormatsCourtsSetupControllerProvider(widget.event))
        .plan;
    if (plan == null) return;
    final made = context.l10n.hostFormatsRotationsMade;
    try {
      await EventSuccessController.generateGuidedRotationsMutation.run(
        ref,
        (tx) => tx
            .get(eventSuccessControllerProvider.notifier)
            .generateGuidedRotations(
              eventId: widget.event.id,
              expectedRevision: plan.liveControlRevision,
            ),
      );
    } on Object {
      return;
    }
    if (mounted) showCatchNotice(context, made);
  }
}
