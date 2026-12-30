import 'dart:async';
import 'dart:math';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/events/access/host_group_duty_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_staff_copy.dart';
import 'package:catch_host_app/live/formats/formats_moving_night.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_assistance_group_staff_repository.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_assistance_group_staff_change.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Saving or removing one group duty, keyed by event.
final hostGroupDutyMutation = Mutation<void>();

/// Who looks after a group at this event, on the event's access screen. It
/// appears for a night that moves ([hostMovingNightView]); each person sees
/// only their own group (`StaffGroupsScreen`).
class HostGroupDutySection extends ConsumerStatefulWidget {
  const HostGroupDutySection({
    super.key,
    required this.organizerId,
    required this.eventId,
  });

  final String organizerId;
  final String eventId;

  @override
  ConsumerState<HostGroupDutySection> createState() =>
      _HostGroupDutySectionState();
}

class _HostGroupDutySectionState extends ConsumerState<HostGroupDutySection> {
  String get eventId => widget.eventId;
  String get organizerId => widget.organizerId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(watchEventProvider(eventId)),
    );
    final event = read.value;
    if (event == null || hostMovingNightView(event) == null) {
      // Most events have no groups to staff, so nothing shows while it loads.
      return event == null && read.error != null
          ? CatchSection.failed(
              title: l10n.hostGroupDutiesTitle,
              message: l10n.loadFailedThisEvent,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: () => ref.invalidate(watchEventProvider(eventId)),
            )
          : const SizedBox.shrink();
    }
    final staff = eventGroupStaffProvider(
      organizerId: organizerId,
      eventId: eventId,
    );
    final saving = ref.watch(hostGroupDutyMutation(eventId));
    final now = ref.watch(appClockProvider).now();
    final window = AssistanceGroupDutyWindow(event.endTime);
    final groups = _groups(l10n, event);
    return CatchSection(
      title: l10n.hostGroupDutiesTitle,
      children: [
        CatchStack(
          children: [
            CatchText(
              l10n.hostGroupDutiesBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (saving.hasError)
              CatchLocalizedErrorBanner(
                (saving as MutationError<void>).error,
                context: AppErrorContext.event,
              ),
            CatchAsyncBoundary<List<EventGroupStaffDuty>>(
              value: ref.watch(staff),
              errorContext: AppErrorContext.event,
              onRetry: () => ref.invalidate(staff),
              loadingBuilder: (_) => const CatchSection.loading(rows: 1),
              errorBuilder: (_, _, _, onRetry) => CatchSection.failed(
                message: l10n.loadFailedYourHelpers,
                retryLabel: l10n.sharedActionTryAgain,
                onRetry: onRetry,
              ),
              builder: (context, duties) => switch (CatchFilled.of(duties)) {
                null => const SizedBox.shrink(),
                final duties => CatchSection(
                  children: [
                    for (final duty in duties)
                      CatchIndexRow(
                        key: ValueKey('group-duty.${duty.uid}.${duty.groupId}'),
                        title: duty.displayName,
                        subtitle:
                            '${_label(l10n, groups, duty.groupId)} · '
                            '${assistanceGroupDutyLabel(l10n, duty.duty)}',
                        body: _ends(l10n, duty, now),
                        onTap: null,
                        end: CatchRowEnd.action(
                          label: l10n.hostEventRehearsalStaffRemove,
                          onPressed: saving.isPending
                              ? null
                              : () => unawaited(
                                  _remove(
                                    duty,
                                    _label(l10n, groups, duty.groupId),
                                  ),
                                ),
                        ),
                      ),
                  ],
                ),
              },
            ),
            if (window.closedAt(now))
              CatchText(
                l10n.hostGroupDutiesEnded,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              )
            else if (now.isBefore(window.opensAt))
              CatchText(
                l10n.hostGroupDutiesTooEarly(
                  date: AppTimeFormatters.dateTime(window.opensAt),
                ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              )
            else
              CatchButton(
                key: const ValueKey('group-duty.add'),
                label: l10n.hostGroupDutiesAdd,
                leading: CatchIcon(CatchIcons.addPerson),
                variant: CatchButtonVariant.secondary,
                fullWidth: true,
                status: saving.isPending
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: saving.isPending
                    ? null
                    : () => unawaited(_add(event, groups, window.endsAt)),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _add(
    Event event,
    List<({String id, String label})> groups,
    DateTime until,
  ) async {
    final input = await showCatchBottomSheet<HostGroupDutyInput>(
      context: context,
      builder: (_) =>
          HostGroupDutySheet(groups: groups, paceGroups: _paced(event)),
    );
    if (input == null || !mounted) return;
    await _save(
      groupId: input.groupId,
      person: EventGroupStaffByPhone(input.phoneNumber),
      decision: AssistanceAssignGroupDuty(
        duty: input.duty,
        expiresAt: until.millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> _remove(EventGroupStaffDuty duty, String group) async {
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      copy: catchDialogCopy(l10n),
      context: context,
      title: l10n.hostEventRehearsalStaffRemove,
      message: l10n.hostGroupDutiesRemoveBody(
        name: duty.displayName,
        group: group,
      ),
      confirmLabel: l10n.hostEventRehearsalStaffRemove,
      danger: true,
    );
    if (confirmed != true || !mounted) return;
    await _save(
      groupId: duty.groupId,
      person: EventGroupStaffKnown(duty.uid),
      decision: const AssistanceRemoveGroupDuty(),
    );
  }

  Future<void> _save({
    required String groupId,
    required EventGroupStaffPerson person,
    required AssistanceGroupStaffDecision decision,
  }) async {
    try {
      await hostGroupDutyMutation(eventId).run(
        ref,
        (tx) => tx
            .get(eventAssistanceGroupStaffRepositoryProvider)
            .save(
              scope: EventAssistanceGroupScope(
                organizerId: organizerId,
                eventId: eventId,
                groupId: groupId,
              ),
              person: person,
              decision: decision,
              requestId: 'group-staff:${_randomId()}',
            ),
      );
    } on Object {
      // The section shows the failure from the mutation; the list is a
      // listener, so it shows what was saved.
    }
  }
}

bool _paced(Event event) =>
    event.eventFormat.routePlan?.groupStrategy ==
        RouteGroupStrategy.paceGroups &&
    (event.eventFormat.routePlan?.paceGroups.isNotEmpty ?? false);

List<({String id, String label})> _groups(AppLocalizations l10n, Event event) =>
    _paced(event)
    ? [
        for (final group in event.eventFormat.routePlan!.paceGroups)
          (id: group.id, label: group.label),
      ]
    : [(id: 'event:whole', label: l10n.eventAssistanceMovementEveryone)];

String _label(
  AppLocalizations l10n,
  List<({String id, String label})> groups,
  String groupId,
) =>
    groups.where((group) => group.id == groupId).firstOrNull?.label ??
    l10n.hostEventRehearsalStaffFormerGroup;

String _ends(AppLocalizations l10n, EventGroupStaffDuty duty, DateTime now) {
  final end = DateTime.fromMillisecondsSinceEpoch(duty.expiresAt);
  return end.isAfter(now)
      ? l10n.hostGroupDutiesUntil(date: AppTimeFormatters.dateTime(end))
      : l10n.hostEventRehearsalStaffExpired;
}

String _randomId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}
