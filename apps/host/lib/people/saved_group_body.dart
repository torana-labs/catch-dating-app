import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_host_app/people/people_filter_labels.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_host_app/people/widgets/saved_group_people_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The typed field here whose length the server limits.
enum _SavedGroupField { name }

/// A saved group: its name while it is new, its rules (Went to, the filters
/// and tags, At least N times, In the last N days), and the people it holds,
/// a page at a time. A hand-picked group has people in place of rules.
class HostSavedGroupBody extends StatelessWidget {
  const HostSavedGroupBody({
    super.key,
    required this.state,
    required this.atLeast,
    required this.onAtLeast,
    required this.onOpenPerson,
    required this.onRetry,
    required this.onMorePeople,
    this.name,
    this.onName,
  });

  final HostSavedGroupState state;

  /// The draft's At least value; 0 when the group has no such rule.
  final int atLeast;
  final ValueChanged<int> onAtLeast;
  final ValueChanged<HostSavedAudiencePreviewContact> onOpenPerson;
  final VoidCallback onRetry;

  /// Lists the next page of the group's people.
  final VoidCallback onMorePeople;

  /// The new group's name; null for a saved group.
  final String? name;
  final ValueChanged<String>? onName;

  /// The stepper's range.
  static const int fewest = 1;
  static const int most = 20;

  static final _limits = <Object, CatchFieldLimits>{
    _SavedGroupField.name: CatchContractConstraints
        .upsertOrganizerSavedAudienceCallablePayloadName
        .limits,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    return CatchFormScope(
      limits: _limits,
      child: CatchDataBody<HostSavedGroupState>(
        data: switch (state.status) {
          HostSavedGroupStatus.loading => const CatchData.loading(),
          HostSavedGroupStatus.error => CatchData.failed(
            CatchErrorState(
              title: l10n.hostPeopleGroupErrorTitle,
              message: l10n.hostPeopleGroupErrorBody,
              retryLabel: l10n.hostPeopleRetry,
              onRetry: onRetry,
            ),
          ),
          HostSavedGroupStatus.ready => CatchData.ready(state),
        },
        sample: hostSavedGroupSample,
        sectionsBuilder: (shown) => [
          if (name case final name?)
            CatchTextField(
              key: const ValueKey<String>('host-group-name'),
              field: _SavedGroupField.name,
              label: l10n.hostPeopleGroupName,
              example: l10n.hostPeopleGroupNamePlaceholder,
              value: name,
              onChanged: onName,
            ),
          CatchSection(
            title: l10n.hostPeopleGroupPeopleWho,
            children: [
              if (shown.handPicked)
                CatchFactRow(label: l10n.hostPeopleGroupHandPicked, value: null)
              else ...[
                if (shown.attendedEventId != null)
                  CatchFactRow(
                    label: l10n.hostPeopleGroupWentTo,
                    value: shown.eventTitle ?? l10n.hostPeopleGroupAnEvent,
                  ),
                for (final rule in shown.filterRules) ...[
                  if (rule.tagIds.isNotEmpty)
                    CatchFactRow(
                      label: l10n.hostPeopleFilterTags,
                      value: hostPeopleAnyOf(l10n, [
                        for (final id in rule.tagIds)
                          if (shown.tagLabels case final labels?)
                            labels[id] ?? l10n.hostPeopleGroupTagGone
                          else
                            '…',
                      ]),
                    ),
                  for (final group in HostAudienceFilterGroup.values)
                    if (group.segments.where(rule.segments.contains)
                        case final chosen when chosen.isNotEmpty)
                      CatchFactRow(
                        label: hostPeopleFilterGroupLabel(l10n, group),
                        value: hostPeopleAnyOf(l10n, [
                          for (final segment in chosen)
                            hostPeopleSegmentLabel(l10n, segment),
                        ]),
                      ),
                ],
                // No named row ends in a stepper.
                CatchIndexRow(
                  key: const ValueKey<String>('host-group-at-least'),
                  title: l10n.hostPeopleGroupAtLeast,
                  end: CatchRowEnd.control(
                    CatchStepper(
                      value: identical(shown, state) ? atLeast : shown.atLeast!,
                      // A group made without this rule says so, rather than
                      // showing one that is not there.
                      min: shown.audience != null && shown.atLeast == null
                          ? 0
                          : fewest,
                      max: most,
                      decreaseSemanticLabel: l10n.hostPeopleGroupFewer,
                      increaseSemanticLabel: l10n.hostPeopleGroupMore,
                      valueLabelBuilder: (value) =>
                          l10n.hostPeopleGroupTimes(count: value.toInt()),
                      onChanged: (value) => onAtLeast(value.toInt()),
                    ),
                  ),
                  onTap: null,
                ),
                if (shown.withinDays case final within?)
                  CatchFactRow(
                    label: l10n.hostPeopleGroupInTheLast,
                    value: l10n.hostPeopleGroupDays(count: within),
                  ),
                if (shown.otherRules > 0)
                  CatchFactRow(
                    label: l10n.hostPeopleGroupOtherRules(
                      count: shown.otherRules,
                    ),
                    value: null,
                  ),
              ],
            ],
          ),
          if (shown.audience != null)
            HostSavedGroupPeopleSection(
              state: shown,
              numbers: numbers,
              onOpenPerson: onOpenPerson,
              onMore: onMorePeople,
              onRetry: onRetry,
            ),
        ],
      ),
    );
  }
}
