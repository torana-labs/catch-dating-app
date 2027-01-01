import 'package:catch_host_app/live/assistance/event_assistance_late_join_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_late_join_destination.dart';
import 'package:catch_live/domain/event_assistance_late_join_destinations.dart';
import 'package:catch_live/domain/event_assistance_late_join_setup.dart';
import 'package:catch_live/domain/event_assistance_observation.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Where late guests can join: one kind of place, and which of them.
class EventAssistanceLateJoinDestinationSection extends StatelessWidget {
  const EventAssistanceLateJoinDestinationSection({
    super.key,
    required this.value,
    required this.setup,
    required this.onChanged,
    required this.onHide,
  });
  final LateJoinDestination value;
  final LateJoinSettingSetup setup;
  final ValueChanged<LateJoinDestination> onChanged;

  /// Puts the rules back into a list to read.
  final VoidCallback onHide;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final presets = lateJoinDestinationPresets(setup);
    final index = presets.indexWhere(
      (p) => sameLateJoinDestinationFamily(p, value),
    );
    final selection = switch (value) {
      LateJoinItinerary(:final permittedStopIds) => permittedStopIds.toSet(),
      LateJoinGroupCheckpoints(:final permittedCheckpointIds) =>
        permittedCheckpointIds.toSet(),
      LateJoinFixedPlace() || LateJoinConfirmedProgress() => <String>{},
    };
    final points = <({String id, String label})>[
      for (final option in setup.destinations)
        if ((value, option.target) case (
          LateJoinItinerary(:final itineraryId),
          AssistanceItineraryStop(itineraryId: final route, :final stopId),
        ) when itineraryId == route)
          (id: stopId, label: option.label)
        else if ((value, option.target) case (
          LateJoinGroupCheckpoints(:final routeId, :final groupId),
          AssistanceGroupCheckpoint(
            routeId: final route,
            groupId: final group,
            :final checkpointId,
          ),
        ) when routeId == route && groupId == group)
          (id: checkpointId, label: option.label),
    ];
    void pick(Set<String> selected) {
      // A guest needs at least one place to join.
      if (selected.isEmpty) return;
      final ids = [
        for (final point in points)
          if (selected.contains(point.id)) point.id,
      ];
      switch (value) {
        case LateJoinItinerary(:final itineraryId):
          onChanged(
            LateJoinItinerary(itineraryId: itineraryId, permittedStopIds: ids),
          );
        case LateJoinGroupCheckpoints(:final routeId, :final groupId):
          onChanged(
            LateJoinGroupCheckpoints(
              routeId: routeId,
              groupId: groupId,
              permittedCheckpointIds: ids,
            ),
          );
        case LateJoinFixedPlace() || LateJoinConfirmedProgress():
          break;
      }
    }

    return CatchSection(
      title: l10n.hostFormatsRules,
      action: CatchSectionAction(
        label: l10n.eventAssistanceSettingsHide,
        onPressed: onHide,
      ),
      children: [
        CatchChoiceField<int>(
          key: const ValueKey('lateJoin.destination'),
          label: l10n.eventAssistanceLateJoinWhere,
          help: value is LateJoinConfirmedProgress
              ? l10n.eventAssistanceLateJoinConfirmedBody
              : null,
          value: index < 0 ? null : index,
          options: [
            for (final (i, preset) in presets.indexed)
              CatchSelectionMenuItem(
                value: i,
                label: switch (preset) {
                  LateJoinConfirmedProgress() =>
                    l10n.eventAssistanceLateJoinConfirmed,
                  LateJoinFixedPlace() => lateJoinDestinationLabel(
                    l10n,
                    preset,
                    setup,
                  ),
                  LateJoinItinerary() => l10n.eventAssistanceLateJoinItinerary,
                  LateJoinGroupCheckpoints() =>
                    l10n.eventAssistanceLateJoinCheckpoints,
                },
              ),
          ],
          onChanged: (i) => onChanged(presets[i!]),
        ),
        if (points.isNotEmpty)
          CatchField<String>.choices(
            key: const ValueKey('lateJoin.points'),
            copy: catchFieldCopy(l10n),
            title: l10n.eventAssistanceLateJoinPoints,
            contract: value is LateJoinItinerary
                ? CatchContractConstraints
                      .eventAssistanceLateJoinInputPolicyDestinationPermittedStopIds
                : CatchContractConstraints
                      .eventAssistanceLateJoinInputPolicyDestinationPermittedCheckpointIds,
            values: points.map((p) => p.id).toList(),
            itemLabelBuilder: (id) =>
                points.firstWhere((p) => p.id == id).label,
            selected: selection,
            mode: CatchChipMode.multiple,
            onSelectionChanged: pick,
          ),
        if (value case LateJoinFixedPlace(:final placeId, :final lateEntry))
          CatchChoiceField<LateEntryRule>(
            key: const ValueKey('lateJoin.entry'),
            label: l10n.eventAssistanceLateJoinEntry,
            value: lateEntry,
            options: [
              for (final v in LateEntryRule.values)
                CatchSelectionMenuItem(
                  value: v,
                  label: switch (v) {
                    LateEntryRule.allowed =>
                      l10n.eventAssistanceLateJoinEntryAllowed,
                    LateEntryRule.hostDecision =>
                      l10n.eventAssistanceLateJoinEntryHost,
                    LateEntryRule.closed =>
                      l10n.eventAssistanceLateJoinEntryClosed,
                  },
                ),
            ],
            onChanged: (picked) => onChanged(
              LateJoinFixedPlace(placeId: placeId, lateEntry: picked!),
            ),
          ),
      ],
    );
  }
}
