import 'package:catch_host_app/live/assistance/event_assistance_people_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_commands_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventRehearsalSimulatorBody extends StatefulWidget {
  const EventRehearsalSimulatorBody({
    super.key,
    required this.rehearsal,
    required this.isLoading,
    required this.onBehavior,
    required this.onFault,
    this.error,
  });

  final EventRehearsalBootstrap rehearsal;
  final bool isLoading;

  /// Why the last of its commands did not go through; it stays under them.
  final Object? error;
  final void Function(String actorId, EventRehearsalBehavior behavior)
  onBehavior;
  final ValueChanged<EventRehearsalFault> onFault;

  @override
  State<EventRehearsalSimulatorBody> createState() =>
      _EventRehearsalSimulatorBodyState();
}

class _EventRehearsalSimulatorBodyState
    extends State<EventRehearsalSimulatorBody> {
  String? _actorId;
  EventRehearsalBehavior _behavior = EventRehearsalBehavior.arriveLate;

  /// The last command was a fault, so [EventRehearsalSimulatorBody.error]
  /// belongs under the faults.
  bool _faulted = false;

  @override
  void didUpdateWidget(covariant EventRehearsalSimulatorBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.rehearsal.actors.any((actor) => actor.actorId == _actorId)) {
      _actorId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedActorId =
        _actorId ?? widget.rehearsal.actors.firstOrNull?.actorId;
    final canSimulate =
        widget.rehearsal.session.status == EventRehearsalStatus.running ||
        widget.rehearsal.session.status == EventRehearsalStatus.paused;
    final canChooseFault =
        widget.rehearsal.session.status != EventRehearsalStatus.complete &&
        widget.rehearsal.session.status != EventRehearsalStatus.expired;
    final l10n = context.l10n;
    final problem = switch (widget.error) {
      null => null,
      final error => CatchLocalizedErrorBanner(
        error,
        context: AppErrorContext.event,
      ),
    };
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title: l10n.hostEventRehearsalSimulationTitle,
          footer: EventRehearsalSectionFooter(
            body: canSimulate
                ? l10n.hostEventRehearsalSimulationBody
                : l10n.hostEventRehearsalSimulationUnavailable,
            busy: widget.isLoading,
            commands: [
              if (canSimulate && selectedActorId != null)
                (
                  id: 'practice.problem.try',
                  label: l10n.hostEventRehearsalApplyIssue,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () {
                    setState(() => _faulted = false);
                    widget.onBehavior(selectedActorId, _behavior);
                  },
                ),
            ],
            problem: _faulted ? null : problem,
          ),
          children: [
            if (canSimulate) ...[
              CatchChoiceField<String>(
                key: const ValueKey('practice.problem.guest'),
                label: l10n.hostEventRehearsalChooseGuest,
                value: selectedActorId,
                options: [
                  for (final actor in widget.rehearsal.actors)
                    CatchSelectionMenuItem(
                      value: actor.actorId,
                      label: actor.displayName,
                      sublabel: eventRehearsalActorStatusLabel(
                        l10n,
                        actor.status,
                      ),
                    ),
                ],
                onChanged: (actorId) => setState(() => _actorId = actorId),
              ),
              CatchChoiceField<EventRehearsalBehavior>(
                key: const ValueKey('practice.problem.kind'),
                label: l10n.hostEventRehearsalChooseIssue,
                value: _behavior,
                options: [
                  for (final behavior in EventRehearsalBehavior.values)
                    CatchSelectionMenuItem(
                      value: behavior,
                      label: eventRehearsalBehaviorLabel(l10n, behavior),
                    ),
                ],
                onChanged: (behavior) => setState(() => _behavior = behavior!),
              ),
            ],
          ],
        ),
        if (widget.rehearsal.canUseInternalFaults)
          CatchSection(
            title: l10n.hostEventRehearsalQaFaultsTitle,
            footer: EventRehearsalSectionFooter(
              body: l10n.hostEventRehearsalQaFaultsBody,
              problem: _faulted ? problem : null,
            ),
            children: [
              CatchChoiceField<EventRehearsalFault>(
                key: const ValueKey('practice.fault'),
                label: l10n.hostEventRehearsalChooseFault,
                value: widget.rehearsal.session.fault,
                options: [
                  for (final fault in EventRehearsalFault.values)
                    CatchSelectionMenuItem(
                      value: fault,
                      label: eventRehearsalFaultLabel(l10n, fault),
                    ),
                ],
                onChanged: canChooseFault
                    ? (fault) {
                        if (widget.isLoading) return;
                        setState(() => _faulted = true);
                        widget.onFault(fault!);
                      }
                    : null,
              ),
            ],
          ),
      ],
    );
  }
}

class EventRehearsalRosterSection extends StatelessWidget {
  const EventRehearsalRosterSection({super.key, required this.rehearsal});

  final EventRehearsalBootstrap rehearsal;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return EventAssistancePeopleSection(
      title: l10n.hostEventRehearsalRosterTitle,
      about: l10n.hostEventRehearsalRoomSummary(
        present: rehearsal.presentCount,
        total: rehearsal.actors.length,
        unresolved: rehearsal.unresolvedCount,
      ),
      people: [
        for (final actor in rehearsal.actors)
          (
            name: actor.displayName,
            row: CatchPersonRow(
              key: ValueKey('practice.guest.${actor.actorId}'),
              name: actor.displayName,
              support: [
                eventRehearsalActorStatusLabel(l10n, actor.status),
                if (actor.optedOut) l10n.hostEventRehearsalBehaviorOptOut,
                if (actor.helpRequested) l10n.hostEventRehearsalSignalHelp,
                if (actor.promptCompleted)
                  l10n.hostEventRehearsalSignalPromptComplete,
              ].join(' · '),
            ),
          ),
      ],
    );
  }
}

class EventRehearsalRecapSection extends StatelessWidget {
  const EventRehearsalRecapSection({
    super.key,
    required this.rehearsal,
    required this.isLoading,
    required this.onReset,
    required this.onFork,
    required this.onExport,
    this.error,
  });

  final EventRehearsalBootstrap rehearsal;
  final bool isLoading;

  /// Why the last of its commands did not go through; it stays under them.
  final Object? error;
  final VoidCallback onReset;
  final VoidCallback onFork;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchSection(
          title: l10n.hostEventRehearsalRecapTitle,
          footer: EventRehearsalSectionFooter(
            body: l10n.hostEventRehearsalRecapBody(
              actions: rehearsal.session.actionCount,
              seed: rehearsal.session.seed,
              revision: rehearsal.session.runtimeRevision,
            ),
            busy: isLoading,
            commands: [
              (
                id: 'practice.reset',
                label: l10n.hostEventRehearsalReset,
                variant: CatchButtonVariant.secondary,
                onPressed: onReset,
              ),
              (
                id: 'practice.copy',
                label: l10n.hostEventRehearsalFork,
                variant: CatchButtonVariant.secondary,
                onPressed: onFork,
              ),
              (
                id: 'practice.export',
                label: l10n.hostEventRehearsalExport,
                variant: CatchButtonVariant.quiet,
                onPressed: onExport,
              ),
            ],
            problem: switch (error) {
              null => null,
              final error => CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.event,
              ),
            },
          ),
          children: const [],
        ),
        if (rehearsal.actions.isNotEmpty)
          CatchSection(
            title: l10n.hostEventRehearsalRecentActions,
            children: [
              for (final action in rehearsal.actions.reversed.take(8))
                CatchFactRow(
                  label: eventRehearsalActionNameLabel(l10n, action.name),
                  value: l10n.hostEventRehearsalActionRevision(
                    kind: eventRehearsalActionKindLabel(l10n, action.kind),
                    revision: action.runtimeRevision,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
