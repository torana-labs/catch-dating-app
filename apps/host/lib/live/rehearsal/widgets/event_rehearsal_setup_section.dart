import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_setup_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The practice event's setup: a way into it before the start, and only to read
/// once it is under way.
class EventRehearsalSetupSection extends StatelessWidget {
  const EventRehearsalSetupSection({
    super.key,
    required this.session,
    required this.onSave,
    this.error,
  });

  final EventRehearsalSession session;
  final EventRehearsalSetupSave onSave;

  /// Why the last save failed, for a sheet closed before the answer came.
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final setup = session.setup;
    final movement = setup.movementSimulation;
    final scenario = eventRehearsalScenarioTitle(l10n, session.scenario);
    return CatchSection(
      title: l10n.hostEventRehearsalSetupTitle,
      footer: session.canEditSetup
          ? switch (error) {
              null => null,
              final error => CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.event,
              ),
            }
          : CatchText(
              l10n.hostEventRehearsalSetupFrozen,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
      children: [
        if (session.canEditSetup)
          CatchLinkRow(
            key: const ValueKey('practice.setup'),
            title: setup.title,
            support: scenario,
            onTap: () => showCatchBottomSheet<void>(
              context: context,
              builder: (_) =>
                  EventRehearsalSetupSheet(session: session, onSave: onSave),
            ),
          )
        else
          CatchFactRow(label: setup.title, value: scenario),
        if (movement != null)
          CatchFactRow(
            label: l10n.hostEventRehearsalMovementTitle,
            value: [
              l10n.hostEventRehearsalMovementSummary(
                itineraryCount: movement.itinerary.length,
                routePointCount: movement.routePlan?.path.length ?? 0,
                positionCount: movement.livePositions.length,
              ),
              ?movement.lateArrivalGuidance,
            ].join('\n'),
          ),
      ],
    );
  }
}
