import 'package:catch_formats/domain/event_entry_settings.dart';
import 'package:catch_formats/domain/event_run_settings.dart';
import 'package:catch_formats/domain/event_success_feature_state.dart';
import 'package:catch_formats/domain/event_success_playbooks.dart';
import 'package:catch_formats/domain/event_success_structure.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_platform/schema_contracts/generated/event_plan_presets.g.dart';

/// Values a host can start setting an event up from: the same ones an
/// assistant's `event.plan` starts from (contracts/catalogs/event_plan_presets.json).
/// It only fills in a draft. Any of them can be changed, and nothing keeps
/// which one it was.
class EventRunPreset {
  EventRunPreset._(this._contract);

  static final List<EventRunPreset> all = List.unmodifiable(
    eventPlanPresetContracts.map(EventRunPreset._),
  );

  final EventPlanPresetContract _contract;

  String get id => _contract.id;
  String get label => _contract.label;
  String get summary => _contract.summary;

  /// [draft] with who signs up together, what the groups go by, how the event
  /// moves on and what it records filled in. Questions, and rules that read
  /// their answers, are set where the form is.
  EventSuccessHostDraft fill(EventSuccessHostDraft draft) {
    final entry = EventEntrySettings.fromJson(_contract.entry);
    var structure = draft.structureConfig.copyWith(
      unitKind: entry.kind == EventEntryKind.pair
          ? EventSuccessUnitKind.pairs
          : EventSuccessUnitKind.teams,
      unitSize: entry.maxMembers,
      unitCount: null,
      rotationIntervalMinutes: null,
      topology: EventSuccessTopology.set,
      balanceActivityAttributes: const [],
      clusterActivityAttributes: const [],
      coverActivityAttributes: const [],
    );
    for (final rule in _contract.rules) {
      if (rule case {
        'fact': {'source': 'activity', 'key': final String key},
        'mode': final String mode,
      }) {
        structure = structure.withObjective(
          EventSuccessActivityAssignmentAttribute.values.byName(key),
          switch (mode) {
            'balance' => EventSuccessAttributeObjective.balance,
            'together' => EventSuccessAttributeObjective.cluster,
            _ => EventSuccessAttributeObjective.cover,
          },
        );
      }
    }
    return draft
        .copyWith(
          selectedModuleIds: {
            ...draft.selectedModuleIds.where(
              (id) =>
                  id != EventSuccessModuleCatalog.guidedRotations.id &&
                  id != EventSuccessModuleCatalog.liveReveal.id,
            ),
            EventSuccessModuleCatalog.microPods.id,
          },
          structureConfig: structure,
          signUpTogether: true,
          progression: EventProgression.fromJson(_contract.progression),
          result: EventResultSettings.fromJson(_contract.result),
        )
        .withPlacesToPlay();
  }
}
