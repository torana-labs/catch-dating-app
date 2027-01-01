import 'dart:async';
import 'dart:math';

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/route_event_plan.dart';
import 'package:catch_host_app/events/access/host_group_duty_sheet.dart';
import 'package:catch_host_app/events/access/staff_phone.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_staff_copy.dart';
import 'package:catch_host_app/live/formats/formats_moving_night.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_assistance_group_staff_repository.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_assistance_group_staff_change.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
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
  /// The duty whose Remove was pressed last; null for adding someone.
  String? _pressed;

  /// The organizer's own country code, for a new person's number.
  String? _dialCode;

  String get eventId => widget.eventId;
  String get organizerId => widget.organizerId;

  @override
  Widget build(BuildContext context) {
    final read = catchAsyncStateFromAsyncValue(
      ref.watch(watchEventProvider(eventId)),
    );
    final event = read.value;
    if (event == null || hostMovingNightView(event) == null) {
      // Most events have no groups to staff, so nothing shows while it loads.
      return switch (read.error) {
        final error? when event == null => CatchLocalizedErrorBanner(
          error,
          context: AppErrorContext.event,
        ),
        _ => const SizedBox.shrink(),
      };
    }
    final l10n = context.l10n;
    _dialCode = staffDialCode(
      catchAsyncStateFromAsyncValue(
        ref.watch(watchOrganizerProvider(organizerId)),
      ).value,
    );
    final staff = eventGroupStaffProvider(
      organizerId: organizerId,
      eventId: eventId,
    );
    final saving = ref.watch(hostGroupDutyMutation(eventId));
    final now = ref.watch(appClockProvider).now();
    final window = AssistanceGroupDutyWindow(event.endTime);
    final groups = _groups(l10n, event);
    final duties = catchAsyncStateFromAsyncValue(ref.watch(staff));
    final loading = !duties.hasData && duties.error == null;
    final early = now.isBefore(window.opensAt);
    final failure = failedMutationError(saving);
    return CatchStack(
      children: [
        CatchSection(
          title: l10n.hostGroupDutiesTitle,
          more: loading || early || window.closedAt(now)
              ? null
              : CatchSectionMore(
                  key: const ValueKey('group-duty.add'),
                  label: l10n.hostGroupDutiesAdd,
                  onPressed: () =>
                      unawaited(_add(event, groups, window.endsAt)),
                  status: saving.isPending && _pressed == null
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  error: switch (failure) {
                    final error? when _pressed == null => appErrorMessage(
                      error,
                      l10n: l10n,
                      context: AppErrorContext.event,
                    ),
                    _ => null,
                  },
                ),
          children: [
            CatchText(
              l10n.hostGroupDutiesBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (duties.error case final error? when !duties.hasData)
              CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.event,
                onRetry: () => ref.invalidate(staff),
              ),
            for (final duty
                in loading
                    ? [_sample(now)]
                    : duties.value ?? const <EventGroupStaffDuty>[]) ...[
              if (failure != null && _pressed == _key(duty))
                CatchLocalizedErrorBanner(
                  failure,
                  context: AppErrorContext.event,
                ),
              CatchSkeleton.content(
                key: ValueKey('group-duty.${duty.uid}.${duty.groupId}'),
                enabled: loading,
                child: CatchPersonRow(
                  name: duty.displayName,
                  support: [
                    _label(l10n, groups, duty.groupId),
                    assistanceGroupDutyLabel(l10n, duty.duty),
                    _ends(l10n, duty, now),
                  ].join(' · '),
                  action: CatchRowEndAction(
                    label: l10n.hostEventRehearsalStaffRemove,
                    // The row has no spinner: its button fades while it goes.
                    onPressed: saving.isPending && _pressed == _key(duty)
                        ? null
                        : () => unawaited(
                            _remove(duty, _label(l10n, groups, duty.groupId)),
                          ),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (window.closedAt(now))
          CatchText(
            l10n.hostGroupDutiesEnded,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          )
        else if (early)
          CatchText(
            l10n.hostGroupDutiesTooEarly(
              date: AppTimeFormatters.dateTime(window.opensAt),
            ),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
      ],
    );
  }

  Future<void> _add(
    Event event,
    List<({String id, String label})> groups,
    DateTime until,
  ) async {
    if (ref.read(hostGroupDutyMutation(eventId)).isPending) return;
    final input = await showCatchBottomSheet<HostGroupDutyInput>(
      context: context,
      builder: (_) => HostGroupDutySheet(
        groups: groups,
        paceGroups: _paced(event),
        dialCode: _dialCode,
      ),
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
    if (ref.read(hostGroupDutyMutation(eventId)).isPending) return;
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
      pressed: _key(duty),
    );
  }

  Future<void> _save({
    required String groupId,
    required EventGroupStaffPerson person,
    required AssistanceGroupStaffDecision decision,
    String? pressed,
  }) async {
    final mutation = hostGroupDutyMutation(eventId);
    if (ref.read(mutation).isPending) return;
    setState(() => _pressed = pressed);
    try {
      await mutation.run(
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

String _key(EventGroupStaffDuty duty) => '${duty.uid}.${duty.groupId}';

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

/// One person of the usual shape, drawn grey while the list loads.
EventGroupStaffDuty _sample(DateTime now) => EventGroupStaffDuty(
  uid: 'loading',
  displayName: CatchSkeleton.samplePersonName,
  groupId: 'loading',
  duty: AssistanceGroupDuty.lead,
  expiresAt: now.millisecondsSinceEpoch + 1,
);

String _ends(AppLocalizations l10n, EventGroupStaffDuty duty, DateTime now) {
  final end = DateTime.fromMillisecondsSinceEpoch(duty.expiresAt);
  return end.isAfter(now)
      ? l10n.hostsEventStaffExpires(
          date:
              '${AppTimeFormatters.shortWeekday(end)} '
              '${AppTimeFormatters.time(end)}',
        )
      : l10n.hostEventRehearsalStaffExpired;
}

String _randomId() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}
