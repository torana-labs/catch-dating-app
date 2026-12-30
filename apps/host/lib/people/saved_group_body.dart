import 'dart:async';

import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_host_app/people/people_filter_labels.dart';
import 'package:catch_host_app/people/saved_group_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// A saved group in board order: the rule tile (Went to, the filters and tags,
/// At least N times, In the last N days), how many people match with the first few, and the
/// name field while the group is new. A hand-picked group lists everyone
/// in it instead, a page at a time, with Show more under the list.
class HostSavedGroupBody extends StatelessWidget {
  const HostSavedGroupBody({
    super.key,
    required this.state,
    required this.atLeast,
    required this.onAtLeast,
    required this.onOpenPerson,
    required this.onRetry,
    this.onMoreMembers,
    this.name,
    required this.onAddPeople,
    required this.rulesFocus,
    this.busy = false,
  });

  final HostSavedGroupState state;

  /// The draft's At least value; 0 when the group has no such rule.
  final int atLeast;
  final ValueChanged<int> onAtLeast;
  final ValueChanged<HostSavedAudiencePreviewContact> onOpenPerson;
  final VoidCallback onRetry;

  /// Opens People, to find somebody for a group picked by hand.
  final VoidCallback onAddPeople;

  /// The rules' focus, which Change rules moves to when nobody matches.
  final FocusNode rulesFocus;

  /// Lists the next page of a hand-picked group's people.
  final VoidCallback? onMoreMembers;

  /// The new group's name field; null for a saved group.
  final TextEditingController? name;

  /// A save or delete is on its way.
  final bool busy;

  /// The stepper's range.
  static const int fewest = 1;
  static const int most = 20;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case HostSavedGroupStatus.loading:
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.rows),
        );
      case HostSavedGroupStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            state.error ?? StateError('The group could not be read'),
            title: l10n.hostPeopleGroupErrorTitle,
            context: AppErrorContext.organizer,
            onRetry: onRetry,
          ),
        );
      case HostSavedGroupStatus.ready:
        break;
    }
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final eventTitle = state.eventTitle;
    final within = state.withinDays;
    // A group made without this rule says so, rather than showing one that
    // is not there.
    final canBeUnset = state.audience != null && state.atLeast == null;
    final rules = CatchSurface(
      child: CatchStack(
        gap: CatchStackGap.g4,
        children: [
          CatchText(
            l10n.hostPeopleGroupPeopleWho,
            variant: CatchTextVariant.labelKicker,
            tone: CatchTextTone.secondary,
          ),
          if (state.handPicked)
            CatchIndexRow(
              title: l10n.hostPeopleGroupHandPicked,
              end: CatchRowEnd.value(
                state.definition == null
                    ? null
                    : numbers.format(
                        state.definition!.selectedContactIds.length,
                      ),
              ),
              onTap: null,
            )
          else ...[
            if (state.attendedEventId != null)
              CatchIndexRow(
                title: l10n.hostPeopleGroupWentTo,
                end: CatchRowEnd.value(
                  eventTitle ?? l10n.hostPeopleGroupAnEvent,
                ),
                onTap: null,
              ),
            for (final rule in state.filterRules) ...[
              if (rule.tagIds.isNotEmpty)
                CatchIndexRow(
                  title: l10n.hostPeopleFilterTags,
                  subtitle: hostPeopleAnyOf(l10n, [
                    for (final id in rule.tagIds)
                      if (state.tagLabels case final labels?)
                        labels[id] ?? l10n.hostPeopleGroupTagGone
                      else
                        '…',
                  ]),
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
              for (final group in HostAudienceFilterGroup.values)
                if (group.segments.where(rule.segments.contains)
                    case final chosen when chosen.isNotEmpty)
                  CatchIndexRow(
                    title: hostPeopleFilterGroupLabel(l10n, group),
                    subtitle: hostPeopleAnyOf(l10n, [
                      for (final segment in chosen)
                        hostPeopleSegmentLabel(l10n, segment),
                    ]),
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
            ],
            CatchIndexRow(
              key: const ValueKey<String>('host-group-at-least'),
              title: l10n.hostPeopleGroupAtLeast,
              end: CatchRowEnd.control(
                CatchStepper(
                  value: atLeast,
                  min: canBeUnset ? 0 : fewest,
                  max: most,
                  enabled: !busy,
                  decreaseSemanticLabel: l10n.hostPeopleGroupFewer,
                  increaseSemanticLabel: l10n.hostPeopleGroupMore,
                  valueLabelBuilder: (value) =>
                      l10n.hostPeopleGroupTimes(count: value.toInt()),
                  onChanged: (value) => onAtLeast(value.toInt()),
                ),
              ),
              onTap: null,
            ),
            if (within != null)
              CatchIndexRow(
                title: l10n.hostPeopleGroupInTheLast,
                end: CatchRowEnd.value(l10n.hostPeopleGroupDays(count: within)),
                onTap: null,
              ),
            if (state.otherRules > 0)
              CatchIndexRow(
                title: l10n.hostPeopleGroupOtherRules(count: state.otherRules),
                onTap: null,
                end: const CatchRowEnd.none(),
              ),
          ],
        ],
      ),
    );
    final chosenCount = state.definition?.selectedContactIds.length ?? 0;
    final chosen = l10n.hostPeopleGroupMembers(
      count: chosenCount,
      people: numbers.format(chosenCount),
    );

    final members = state.members;
    final Widget handPicked;
    if (members == null) {
      handPicked = state.membersFailed
          ? CatchSection.failed(
              title: chosen,
              message: l10n.hostPeopleGroupErrorTitle,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onRetry,
            )
          : CatchSection.loading(title: chosen, rows: 3);
    } else {
      final more = onMoreMembers;
      handPicked = CatchStack(
        gap: CatchStackGap.g8,
        children: [
          CatchSection(
            title: members.isEmpty ? null : chosen,
            whenEmpty: CatchEmptyReason.firstUse(
              title: l10n.emptyAGroupYouFillYourselfTitle,
              action: CatchEmptyAction(
                key: const ValueKey<String>('host-group-add-people'),
                label: l10n.emptyAGroupYouFillYourselfAction,
                onPressed: onAddPeople,
              ),
            ),
            children: [
              for (final member in members)
                if (member.displayName case final displayName?)
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'host-group-member-${member.contactId}',
                    ),
                    title: displayName,
                    leading: CatchAvatar.system(
                      size: CatchAvatarSize.md,
                      name: displayName,
                    ),
                    density: CatchIndexRowSize.compact,
                    onTap: () => onOpenPerson(
                      HostSavedAudiencePreviewContact(
                        contactId: member.contactId,
                        displayName: displayName,
                      ),
                    ),
                    end: const CatchRowEnd.opens(),
                  )
                else
                  CatchIndexRow(
                    key: ValueKey<String>(
                      'host-group-member-${member.contactId}',
                    ),
                    title: l10n.hostPeopleGroupMemberGone,
                    subtitle: l10n.hostPeopleGroupMemberGoneBody,
                    density: CatchIndexRowSize.compact,
                    onTap: null,
                    end: const CatchRowEnd.none(),
                  ),
            ],
          ),
          if (state.membersFailed)
            CatchSection.failed(
              key: const ValueKey<String>('host-group-members-failed'),
              message: l10n.loadFailedMorePeople,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onRetry,
            )
          else if (state.moreMembers)
            CatchButton(
              key: const ValueKey<String>('host-group-members-more'),
              label: l10n.hostPeopleShowMore,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              onPressed: more,
            ),
        ],
      );
    }
    final preview = state.preview;
    final audience = state.audience;
    final Widget? match = audience == null
        ? null
        : state.handPicked
        ? handPicked
        : preview == null
        ? (state.previewFailed
              ? CatchSection.failed(
                  message: l10n.hostPeopleGroupErrorTitle,
                  retryLabel: l10n.sharedActionTryAgain,
                  onRetry: onRetry,
                )
              : const CatchSection.loading(rows: 3))
        : CatchSection(
            title: preview.sample.isEmpty
                ? null
                : l10n.hostPeopleGroupMatch(
                    count: preview.matchCount,
                    people: numbers.format(preview.matchCount),
                  ),
            whenEmpty: CatchEmptyReason.noMatch(
              title: l10n.emptyAGroupThatFillsItselfTitle,
              clear: CatchEmptyAction(
                key: const ValueKey<String>('host-group-change-rules'),
                label: l10n.emptyAGroupThatFillsItselfAction,
                onPressed: () {
                  final focus = rulesFocus;
                  final at = focus.context;
                  focus.requestFocus();
                  if (at != null) {
                    unawaited(
                      Scrollable.ensureVisible(
                        at,
                        duration: CatchMotion.fast,
                        alignment: 0.1,
                      ),
                    );
                  }
                },
              ),
            ),
            children: [
              for (final person in preview.sample)
                CatchIndexRow(
                  key: ValueKey<String>(
                    'host-group-person-${person.contactId}',
                  ),
                  title: person.displayName,
                  leading: CatchAvatar.system(
                    size: CatchAvatarSize.md,
                    name: person.displayName,
                  ),
                  density: CatchIndexRowSize.compact,
                  onTap: () => onOpenPerson(person),
                  end: const CatchRowEnd.opens(),
                ),
            ],
          );
    final nameField = name;
    return CatchPageBody(
      child: CatchStack(
        gap: CatchStackGap.g16,
        children: [
          if (nameField != null)
            CatchFieldLanes.single(
              child: CatchField.input(
                key: const ValueKey<String>('host-group-name'),
                copy: catchFieldCopy(l10n),
                title: l10n.hostPeopleGroupName,
                contractExemption: 'Saved group name the host types.',
                controller: nameField,
                placeholder: l10n.hostPeopleGroupNamePlaceholder,
                maxLength: 80,
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
          Focus(focusNode: rulesFocus, child: rules),
          ?match,
        ],
      ),
    );
  }
}
