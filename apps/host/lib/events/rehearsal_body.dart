import 'package:catch_host_app/events/rehearsal_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A rehearsal: what it is, and the plan's steps with the one to practise now.
class HostRehearsalBody extends StatelessWidget {
  const HostRehearsalBody({
    super.key,
    required this.state,
    required this.onRetry,
  });

  final HostRehearsalState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<HostRehearsalState>(
      data: switch (state.status) {
        HostRehearsalStatus.loading => const CatchData.loading(),
        HostRehearsalStatus.missing => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.noResults,
            title: l10n.hostEventsRehearsalGone,
            message: l10n.hostEventsMissingBody,
          ),
        ),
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
        ];
      },
    );
  }
}
