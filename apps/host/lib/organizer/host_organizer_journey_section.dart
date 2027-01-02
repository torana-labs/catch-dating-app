import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_journey_repository.dart';
import 'package:catch_organizers/domain/organizer_journey.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final _scheme = RegExp(r'^https?://');

/// One page's journey: a notice while the caller's claim is checked, then the
/// steps so far and what comes next.
class HostOrganizerJourneySection extends StatelessWidget {
  const HostOrganizerJourneySection({
    super.key,
    required this.journey,
    this.titled = true,
  });

  /// The first steps, for the outlines while they load.
  static final sample = OrganizerJourney(
    organizerId: '',
    organizerName: CatchSkeleton.sampleRecordTitle,
    waitingClaim: false,
    steps: [
      for (final kind in const [
        OrganizerJourneyStepKind.listed,
        OrganizerJourneyStepKind.claimed,
        OrganizerJourneyStepKind.firstEvent,
      ])
        OrganizerJourneyStep(kind: kind, at: DateTime(2026), detail: null),
    ],
    next: null,
  );

  final OrganizerJourney journey;

  /// Off on a screen whose bar already says it.
  final bool titled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    const day = AppTimeFormatters.monthDay;
    final name = journey.organizerName;
    final steps = journey.steps;
    final waitingIndex = journey.waitingClaim
        ? steps.lastIndexWhere(
            (step) => step.kind == OrganizerJourneyStepKind.claimRequested,
          )
        : -1;
    final next = journey.next;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (journey.waitingClaim) ...[
          CatchNotice.inline(
            title: l10n.hostJourneyWaitingTitle,
            body: l10n.hostJourneyWaitingBody,
          ),
          const SizedBox(height: CatchSpacing.s4),
        ],
        CatchSection(
          title: titled ? l10n.hostJourneyTitle : null,
          children: [
            CatchTimelineList(
              steps: [
                for (final (index, step) in steps.indexed)
                  CatchSectionStep(
                    title: switch (step.kind) {
                      OrganizerJourneyStepKind.nominated =>
                        l10n.hostJourneyNominated(name: name),
                      OrganizerJourneyStepKind.listed => l10n.hostJourneyListed,
                      OrganizerJourneyStepKind.claimRequested =>
                        l10n.hostJourneyClaimRequested,
                      OrganizerJourneyStepKind.claimRejected =>
                        l10n.hostJourneyClaimRejected,
                      OrganizerJourneyStepKind.claimed =>
                        l10n.hostJourneyClaimed,
                      OrganizerJourneyStepKind.firstEvent =>
                        l10n.hostJourneyFirstEvent,
                      OrganizerJourneyStepKind.firstPaidBooking =>
                        l10n.hostJourneyFirstPaidBooking,
                    },
                    subtitle: switch (step.kind) {
                      OrganizerJourneyStepKind.nominated =>
                        step.detail == null
                            ? null
                            : l10n.hostJourneyBuiltFrom(
                                source: step.detail!.replaceFirst(_scheme, ''),
                              ),
                      OrganizerJourneyStepKind.firstEvent => step.detail,
                      _ => null,
                    },
                    meta: step.at == null ? null : day(step.at!),
                    status: index == waitingIndex
                        ? CatchSectionStepStatus.current
                        : CatchSectionStepStatus.done,
                    tone: index == waitingIndex
                        ? CatchSectionStepTone.warning
                        : CatchSectionStepTone.neutral,
                  ),
                if (next != null)
                  CatchSectionStep(
                    title: switch (next) {
                      OrganizerJourneyNext.runYourPage =>
                        l10n.hostJourneyRunPage,
                      OrganizerJourneyNext.firstEvent =>
                        l10n.hostJourneyRunFirstEvent,
                    },
                    subtitle: switch (next) {
                      OrganizerJourneyNext.runYourPage =>
                        l10n.hostJourneyRunPageBody,
                      OrganizerJourneyNext.firstEvent => null,
                    },
                    meta: l10n.sharedStatusNext,
                    status: CatchSectionStepStatus.next,
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

/// Today for someone with no organizer yet: any page they're waiting to claim.
/// A failed read shows nothing, because the screen's own way forward still works.
class HostWaitingClaimsSection extends ConsumerWidget {
  const HostWaitingClaimsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final journeys =
        catchAsyncStateFromAsyncValue(
          ref.watch(organizerJourneysProvider(null)),
        ).value ??
        const <OrganizerJourney>[];
    if (journeys.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: CatchInsets.pageBody,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final journey in journeys)
            HostOrganizerJourneySection(
              key: ValueKey('host-waiting-claim-${journey.organizerId}'),
              journey: journey,
            ),
        ],
      ),
    );
  }
}
