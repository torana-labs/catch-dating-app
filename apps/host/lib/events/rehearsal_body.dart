import 'package:catch_host_app/events/rehearsal_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A rehearsal in board order: what it is, the plan's
/// steps with the one to practise now, and Open the practice door and End
/// rehearsal.
class HostRehearsalBody extends StatelessWidget {
  const HostRehearsalBody({
    super.key,
    required this.state,
    required this.onOpenDoor,
    required this.onEnd,
    required this.onRetry,
    this.ending = false,
    this.endError,
  });

  final HostRehearsalState state;
  final VoidCallback onOpenDoor;
  final VoidCallback onEnd;
  final VoidCallback onRetry;

  /// The end command is on its way.
  final bool ending;

  /// Why it could not end; it stays over the button.
  final Object? endError;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostRehearsalState>(
      data: switch (state.status) {
        HostRehearsalStatus.loading => const CatchData.loading(),
        HostRehearsalStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostEventsRehearsalErrorTitle,
            message: l10n.hostEventsErrorBody,
            retryLabel: l10n.hostEventsRetry,
            onRetry: onRetry,
          ),
        ),
        HostRehearsalStatus.running ||
        HostRehearsalStatus.ended => CatchData.ready(state),
      },
      sample: const HostRehearsalState(
        status: HostRehearsalStatus.running,
        guests: 12,
      ),
      sectionsBuilder: (state) {
        final ended = state.status == HostRehearsalStatus.ended;
        return [
          CatchStack(
            children: [
              CatchText(
                ended
                    ? l10n.hostEventsRehearsalEndedTitle
                    : l10n.hostEventsRehearsalTitle,
                variant: CatchTextVariant.pageTitle,
              ),
              CatchText(
                l10n.hostEventsRehearsalBody(count: state.guests),
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          CatchSection(
            empty: l10n.hostEventsRehearsalNoSteps,
            children: [
              if (state.steps.isNotEmpty)
                CatchTimelineList(
                  steps: [
                    for (final step in state.steps)
                      CatchSectionStep(
                        title: step.step.title,
                        subtitle: switch (step.step.hostInstruction.trim()) {
                          '' => null,
                          final what => what,
                        },
                        status: step.status,
                      ),
                  ],
                ),
            ],
          ),
          if (!ended)
            CatchStack(
              children: [
                CatchButton(
                  label: l10n.hostEventsRehearsalOpenDoor,
                  fullWidth: true,
                  onPressed: onOpenDoor,
                ),
                if (endError case final error?)
                  CatchLocalizedErrorBanner(
                    error,
                    context: AppErrorContext.event,
                  ),
                CatchButton(
                  label: l10n.hostEventsRehearsalEnd,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  status: ending
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: onEnd,
                ),
              ],
            ),
        ];
      },
    );
  }
}
