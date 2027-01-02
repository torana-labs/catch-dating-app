import 'dart:async';

import 'package:catch_host_app/live/rehearsal/event_rehearsal_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_details_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Saves the setup of the practice event as it stands now; the answer is whether it went through.
typedef EventRehearsalSetupSave =
    Future<bool> Function(
      EventRehearsalSession session,
      EventRehearsalSetup setup,
      EventRehearsalScenario scenario,
      int actorCount,
    );

enum _SetupField { guests }

/// Changes a practice event before it starts. It closes once that is saved, and
/// stays open with what went wrong when it is not.
class EventRehearsalSetupSheet extends ConsumerStatefulWidget {
  const EventRehearsalSetupSheet({
    super.key,
    required this.session,
    required this.onSave,
  });

  final EventRehearsalSession session;
  final EventRehearsalSetupSave onSave;

  @override
  ConsumerState<EventRehearsalSetupSheet> createState() =>
      _EventRehearsalSetupSheetState();
}

class _EventRehearsalSetupSheetState
    extends ConsumerState<EventRehearsalSetupSheet> {
  late final EventRehearsalSetup _before = widget.session.setup;
  late final Map<EventRehearsalDetail, String> _texts = {
    EventRehearsalDetail.title: _before.title,
    EventRehearsalDetail.venue: _before.locationName,
    EventRehearsalDetail.goal: _before.hostGoal,
    EventRehearsalDetail.prompt: _before.attendeePrompt,
  };
  late int _minutes = _before.durationMinutes;
  late EventRehearsalScenario _scenario = widget.session.scenario;
  late int _guests = widget.session.actorCount;
  late final Set<EventRehearsalModule> _modules = {..._before.modules};
  bool _checked = false;

  /// A save was sent from here, so its failure belongs here.
  bool _sent = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final saving = ref.watch(EventRehearsalController.setupMutation);
    final error = _sent ? failedMutationError(saving) : null;
    return CatchFormScope(
      limits: {
        _SetupField.guests: CatchContractConstraints
            .createEventRehearsalCallablePayloadActorCount
            .limits,
      },
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchChoiceField<EventRehearsalScenario>(
                key: const ValueKey('practice.setup.scenario'),
                label: l10n.hostEventRehearsalScenario,
                value: _scenario,
                options: [
                  for (final scenario in EventRehearsalScenario.values)
                    CatchSelectionMenuItem(
                      value: scenario,
                      label: eventRehearsalScenarioTitle(l10n, scenario),
                      sublabel: eventRehearsalScenarioBody(l10n, scenario),
                    ),
                ],
                onChanged: (scenario) => setState(() => _scenario = scenario!),
              ),
              CatchStepperField(
                key: const ValueKey('practice.setup.guests'),
                title: l10n.hostRehearsalGuestCount,
                field: _SetupField.guests,
                value: _guests,
                onChanged: (guests) => setState(() => _guests = guests),
              ),
            ],
          ),
          EventRehearsalDetailsSection(
            texts: _texts,
            minutes: _minutes,
            checked: _checked,
            onText: (detail, text) => setState(() => _texts[detail] = text),
            onMinutes: (minutes) => setState(() => _minutes = minutes),
          ),
          CatchSection(
            title: l10n.hostRehearsalPlaybook,
            children: [
              for (final module in EventRehearsalModule.values)
                CatchSettingRow(
                  key: ValueKey('practice.setup.${module.name}'),
                  title: eventRehearsalConfigurationModuleLabel(l10n, module),
                  value: _modules.contains(module),
                  onChanged: (on) => setState(
                    () => on ? _modules.add(module) : _modules.remove(module),
                  ),
                ),
            ],
          ),
        ],
        title: l10n.hostEventRehearsalSetupTitle,
        error: error != null
            ? appErrorMessage(error, l10n: l10n, context: AppErrorContext.event)
            : _checked && _modules.isEmpty
            ? l10n.hostRehearsalSelectModule
            : null,
        primary: CatchDockAction(
          key: const ValueKey('practice.setup.save'),
          label: l10n.hostEventRehearsalStaffSave,
          loading: _sent && saving.isPending,
          onPressed: () => unawaited(_save()),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_texts.values.any((text) => text.trim().isEmpty) ||
        !EventRehearsalDetailsSection.validMinutes(_minutes) ||
        _modules.isEmpty) {
      setState(() => _checked = true);
      return;
    }
    setState(() => _sent = true);
    // Someone else, or a save from here without an answer, may have changed it.
    final session =
        catchAsyncStateFromAsyncValue(
          ref.read(eventRehearsalProvider(widget.session.id)),
        ).value?.session ??
        widget.session;
    final saved = await widget.onSave(
      session,
      EventRehearsalSetup(
        title: _texts[EventRehearsalDetail.title]!.trim(),
        locationName: _texts[EventRehearsalDetail.venue]!.trim(),
        durationMinutes: _minutes,
        hostGoal: _texts[EventRehearsalDetail.goal]!.trim(),
        attendeePrompt: _texts[EventRehearsalDetail.prompt]!.trim(),
        modules: [
          for (final module in EventRehearsalModule.values)
            if (_modules.contains(module)) module,
        ],
        unitOutcome: session.setup.unitOutcome,
        movementSimulation: session.setup.movementSimulation,
      ),
      _scenario,
      _guests,
    );
    // Dismissed meanwhile, it must not take the page below with it.
    if (!saved || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }
}
