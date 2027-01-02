import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_details_section.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_configuration.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

enum _CustomiseField { guests }

/// Changes one rehearsal before it starts: its kind, its guests, its details and
/// what is in it. The organizer's own settings stay as they are.
class EventRehearsalCustomiseSheet extends StatefulWidget {
  const EventRehearsalCustomiseSheet({super.key, required this.configuration});

  final EventRehearsalConfiguration configuration;

  @override
  State<EventRehearsalCustomiseSheet> createState() =>
      _EventRehearsalCustomiseSheetState();
}

class _EventRehearsalCustomiseSheetState
    extends State<EventRehearsalCustomiseSheet> {
  late EventRehearsalConfiguration _draft = widget.configuration;

  /// The texts as the host has them, also while one of them is empty.
  Map<EventRehearsalDetail, String>? _texts;
  bool _checked = false;

  int get _minutes =>
      _draft.durationMinutes ??
      _draft.sourceEvent?.endTime
          .difference(_draft.sourceEvent!.startTime)
          .inMinutes ??
      90;

  Map<EventRehearsalDetail, String> _read(AppLocalizations l10n) => {
    EventRehearsalDetail.title: eventRehearsalConfigurationTitle(l10n, _draft),
    EventRehearsalDetail.venue: eventRehearsalConfigurationVenue(l10n, _draft),
    EventRehearsalDetail.goal:
        _draft.hostGoal ?? _draft.successDefaults.hostGoal,
    EventRehearsalDetail.prompt: eventRehearsalConfigurationPrompt(
      l10n,
      _draft,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final texts = _texts ??= _read(l10n);
    final event = _draft.sourceEvent;
    return CatchFormScope(
      limits: {
        _CustomiseField.guests: CatchContractConstraints
            .createEventRehearsalCallablePayloadActorCount
            .limits,
      },
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchChoiceField<ActivityKind>(
                key: const ValueKey('rehearsal.customise.kind'),
                label: l10n.hostRehearsalEventType,
                value: _draft.format.activityKind,
                options: [
                  for (final kind in {
                    ...ActivityKind.eventCreationDefaults,
                    _draft.format.activityKind,
                  })
                    CatchSelectionMenuItem(value: kind, label: kind.label),
                ],
                onChanged: (kind) => _changeKind(l10n, kind!),
              ),
              if (_draft.useSimulatedGuests)
                CatchStepperField(
                  key: const ValueKey('rehearsal.customise.guests'),
                  title: l10n.hostRehearsalGuestCount,
                  field: _CustomiseField.guests,
                  value: _draft.actorCount,
                  onChanged: (count) => setState(
                    () => _draft = _draft.copyWith(
                      actorCount: count,
                      customActorCount: true,
                    ),
                  ),
                ),
            ],
          ),
          if (event != null)
            CatchSection(
              children: [
                CatchSettingRow(
                  key: const ValueKey('rehearsal.customise.simulated'),
                  title: l10n.hostRehearsalSimulatedGuests,
                  support: _draft.useSimulatedGuests
                      ? null
                      : l10n.hostRehearsalCopiedGuests(
                          count: _draft.sourceGuestCount ?? event.signedUpCount,
                        ),
                  value: _draft.useSimulatedGuests,
                  onChanged: (value) =>
                      setState(() => _draft = _draft.changeGuestSource(value)),
                ),
              ],
            ),
          EventRehearsalDetailsSection(
            texts: texts,
            minutes: _minutes,
            checked: _checked,
            onMinutes: (minutes) => setState(
              () => _draft = _draft.copyWith(durationMinutes: minutes),
            ),
            onText: (detail, text) => setState(() {
              texts[detail] = text;
              _draft = switch (detail) {
                EventRehearsalDetail.title => _draft.copyWith(title: text),
                EventRehearsalDetail.venue => _draft.copyWith(
                  locationName: text,
                ),
                EventRehearsalDetail.goal => _draft.copyWith(hostGoal: text),
                EventRehearsalDetail.prompt => _draft.copyWith(
                  attendeePrompt: text,
                ),
              };
            }),
          ),
          CatchSection(
            title: l10n.hostRehearsalPlaybook,
            children: [
              for (final module in _draft.availableModules)
                CatchSettingRow(
                  key: ValueKey('rehearsal.customise.${module.name}'),
                  title: eventRehearsalConfigurationModuleLabel(l10n, module),
                  support: _draft.canConfigureModule(module)
                      ? null
                      : l10n.hostRehearsalRequiredModule,
                  value: _draft.selectedModules.contains(module),
                  onChanged: !_draft.canConfigureModule(module)
                      ? null
                      : (selected) => setState(
                          () => _draft = _draft.copyWith(
                            moduleOverrides: {
                              ..._draft.moduleOverrides,
                              module: selected,
                            },
                          ),
                        ),
                ),
            ],
          ),
        ],
        title: l10n.hostRehearsalCustomise,
        subtitle: l10n.hostRehearsalChangesLocal,
        error: _checked && _draft.selectedModules.isEmpty
            ? l10n.hostRehearsalSelectModule
            : null,
        primary: CatchDockAction(
          label: l10n.sharedActionDone,
          onPressed: _done,
        ),
        secondary: CatchDockAction(
          label: l10n.hostRehearsalReset,
          onPressed: () => setState(() {
            _draft = _draft.reset();
            _checked = false;
            _texts = null;
          }),
        ),
      ),
    );
  }

  void _done() {
    if (!EventRehearsalDetailsSection.validMinutes(_minutes) ||
        _texts!.values.any((text) => text.trim().isEmpty) ||
        _draft.selectedModules.isEmpty) {
      setState(() => _checked = true);
      return;
    }
    Navigator.of(context).pop(_draft);
  }

  /// Another kind brings its own suggestions; what the host wrote stays.
  void _changeKind(AppLocalizations l10n, ActivityKind kind) {
    if (kind == _draft.format.activityKind) return;
    setState(() {
      _draft = _draft.changeActivity(kind);
      final fresh = _read(l10n);
      if (_draft.hostGoal == null) {
        _texts![EventRehearsalDetail.goal] = fresh[EventRehearsalDetail.goal]!;
      }
      if (_draft.attendeePrompt == null) {
        _texts![EventRehearsalDetail.prompt] =
            fresh[EventRehearsalDetail.prompt]!;
      }
      if (_draft.title == null) {
        _texts![EventRehearsalDetail.title] =
            fresh[EventRehearsalDetail.title]!;
      }
    });
  }
}
