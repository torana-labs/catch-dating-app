import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_lodging_setup.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Social membership review for one guest at a time.
///
/// Pick a guest to read their membership (`readMembership`); a switch per group
/// says whether they are in it, over where that comes from. Saving, in the
/// page's dock, runs `decideMembership`, which records the groups left out as
/// explicit exclusions. These choices never create a room-sharing party. It
/// keeps nothing itself.
class HostProgramLodgingMembershipBody extends StatelessWidget {
  const HostProgramLodgingMembershipBody({
    super.key,
    required this.catalog,
    required this.membership,
    required this.selectedGroups,
    required this.loading,
    required this.error,
    required this.onChooseGuest,
    required this.onGroupsChanged,
  });

  final ProgramLodgingCatalog catalog;

  /// The chosen guest's membership; null until a guest is picked.
  final ProgramLodgingMembership? membership;
  final Set<String> selectedGroups;

  /// The guest just picked is being read.
  final bool loading;

  /// Why the guest could not be read.
  final String? error;
  final ValueChanged<String> onChooseGuest;
  final ValueChanged<Set<String>> onGroupsChanged;

  /// The most groups one membership may include.
  static const maxGroups = 20;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final membership = this.membership;
    final groups = {
      for (final group in catalog.rows('groups'))
        requiredString(group, 'id'): requiredString(group, 'label'),
      if (membership != null)
        for (final group in mapList(membership.json['groups'], 'groups'))
          requiredString(group, 'id'): requiredString(group, 'label'),
    };
    // Where each group comes from: a decision, a suggestion, or neither for
    // one that was there before sources were kept.
    final sources = <String, List<String>>{};
    for (final row in membership?.evidence ?? const <Map<Object?, Object?>>[]) {
      final status = row['selected'] != true
          ? l10n.hostProgramLodgingMembershipSuggested
          : row['included'] == true
          ? l10n.hostProgramLodgingMembershipIncluded
          : l10n.hostProgramLodgingMembershipExcluded;
      (sources[requiredString(row, 'groupId')] ??= []).add(
        '$status · ${requiredString(row, 'sourceLabel')}',
      );
    }
    for (final groupId in membership?.groupIds ?? const <String>[]) {
      sources[groupId] ??= [l10n.hostProgramLodgingMembershipCanonical];
    }
    return CatchPageBody.sections(lane: CatchPageBodySize.reading, [
      CatchText(
        l10n.hostProgramLodgingMembershipHint,
        tone: CatchTextTone.secondary,
      ),
      CatchSection(
        dividers: CatchSectionPlacement.none,
        children: [
          CatchChoiceField<String>(
            key: const ValueKey<String>('host-programme-lodging-member-guest'),
            label: l10n.hostProgramLodgingGuest,
            placeholder: l10n.hostProgramLodgingPickGuest,
            value: membership?.guestId,
            error: error,
            options: [
              for (final guest in catalog.rows('guests'))
                CatchSelectionMenuItem(
                  value: requiredString(guest, 'id'),
                  label: requiredString(guest, 'label'),
                ),
            ],
            onChanged: (id) => onChooseGuest(id!),
          ),
        ],
      ),
      if (loading || membership != null)
        CatchSkeleton.content(
          enabled: loading,
          child: CatchSection(
            key: const ValueKey<String>('host-programme-lodging-member-groups'),
            title: l10n.hostProgramLodgingGroups,
            children: [
              for (final MapEntry(:key, :value) in groups.entries)
                CatchSettingRow(
                  title: value,
                  support: sources[key]?.join('\n'),
                  contractExemption:
                      'One of the groups decideMembership takes as a list.',
                  value: selectedGroups.contains(key),
                  onChanged: (included) => onGroupsChanged(
                    included
                        ? {...selectedGroups, key}
                        : ({...selectedGroups}..remove(key)),
                  ),
                ),
            ],
          ),
        ),
    ]);
  }
}
