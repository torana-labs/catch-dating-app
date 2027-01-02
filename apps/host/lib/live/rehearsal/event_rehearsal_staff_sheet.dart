import 'dart:async';

import 'package:catch_host_app/live/assistance/event_assistance_decision_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_staff_copy.dart'
    show assistanceGroupDutyLabel, assistanceGroupDutyBody;
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/assistance/event_assistance_review_sheet.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_staff_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_assistance_group_staff_change.dart';
import 'package:catch_live/domain/event_rehearsal_staff_change.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One helper's job in the practice: who, which group, what they do and until
/// when. The controller keeps a save that got no answer, so closing the sheet
/// loses nothing.
class EventRehearsalStaffSheet extends ConsumerStatefulWidget {
  const EventRehearsalStaffSheet({super.key, required this.sessionId});
  final String sessionId;

  @override
  ConsumerState<EventRehearsalStaffSheet> createState() =>
      _EventRehearsalStaffSheetState();
}

class _EventRehearsalStaffSheetState
    extends ConsumerState<EventRehearsalStaffSheet> {
  /// Stays in view while the sheet closes, when the controller is done with it.
  RehearsalStaffForm? _shown;

  @override
  Widget build(BuildContext context) {
    final sessionId = widget.sessionId;
    final owner = eventRehearsalStaffControllerProvider(sessionId);
    final controller = ref.read(owner.notifier);
    final l10n = context.l10n;
    void done() => Navigator.of(context).pop();
    final state = ref.watch(owner);
    // The review can go out of date while this is open.
    ref.watch(eventRehearsalAssistanceProvider(sessionId));
    final form = switch (state) {
      RehearsalStaffForm() => _shown = state,
      LiveDecisionIdle() => _shown,
      LiveDecisionUnavailable() => null,
    };
    if (form == null) {
      return EventAssistanceMissingSheet(
        title: l10n.hostEventRehearsalStaffTitle,
        message: l10n.hostEventRehearsalStaffReviewChanged,
        onReload: null,
      );
    }
    final change = form.change;
    final decision = change?.decision;
    final staff = form.review.snapshot.staffReview!;
    final phase = form.phase.whenCurrent(form.review.isCurrent);
    final had = change == null
        ? null
        : staff.operators[change.operatorId]?.duties[change.groupId];

    void save() => unawaited(
      (form.canRetry ? controller.retry() : controller.submit()).then<void>(
        (_) {},
        // The controller keeps the error and the exact save.
        onError: (Object _) {},
      ),
    );

    return EventAssistanceDecisionSheet(
      [
        if (change != null)
          if (decision is AssistanceAssignGroupDuty)
            EventRehearsalStaffFieldsSection(
              form: form,
              change: change,
              decision: decision,
              onChanged: (name, groupId, next) {
                if (phase != EventAssistancePhase.ready) return;
                controller.select(
                  operatorId: change.operatorId,
                  displayName: name,
                  groupId: groupId,
                  decision: next,
                );
              },
            )
          else
            CatchSection(
              children: [
                CatchFactRow(
                  label: change.displayName,
                  value:
                      staff.groups[change.groupId]?.label ??
                      l10n.hostEventRehearsalStaffFormerGroup,
                ),
              ],
            ),
      ],
      title: l10n.hostEventRehearsalStaffTitle,
      phase: phase,
      error: form.error,
      unconfirmed: l10n.hostEventRehearsalStaffPending,
      changed: l10n.hostEventRehearsalStaffReviewChanged,
      saved: l10n.hostEventRehearsalStaffSaved,
      retryLabel: l10n.hostEventRehearsalStaffRetry,
      save: CatchDockAction(
        key: const ValueKey('practice.staff.save'),
        label: decision is AssistanceRemoveGroupDuty
            ? l10n.hostEventRehearsalStaffRemove
            : l10n.hostEventRehearsalStaffSave,
        onPressed: form.canSubmit ? save : null,
      ),
      secondary: had != null && decision is AssistanceAssignGroupDuty
          ? CatchDockAction(
              key: const ValueKey('practice.staff.remove'),
              label: l10n.hostEventRehearsalStaffRemove,
              destructive: true,
              onPressed: () {
                if (phase != EventAssistancePhase.ready) return;
                controller.select(
                  operatorId: change!.operatorId,
                  displayName: change.displayName,
                  groupId: change.groupId,
                  decision: const AssistanceRemoveGroupDuty(),
                );
              },
            )
          : null,
      onRetry: save,
      onReload: () {
        controller.close();
        ref.read(eventRehearsalAssistanceProvider(sessionId).notifier).reload();
        done();
      },
      onDone: done,
    );
  }
}

enum _StaffField { name }

/// The fields of one job. Another group keeps the job where it has one like it.
class EventRehearsalStaffFieldsSection extends StatelessWidget {
  const EventRehearsalStaffFieldsSection({
    super.key,
    required this.form,
    required this.change,
    required this.decision,
    required this.onChanged,
  });

  final RehearsalStaffForm form;
  final RehearsalStaffChange change;
  final AssistanceAssignGroupDuty decision;
  final void Function(
    String name,
    String groupId,
    AssistanceAssignGroupDuty decision,
  )
  onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final staff = form.review.snapshot.staffReview!;
    final end =
        staff.session.virtualStartedAt!.millisecondsSinceEpoch +
        staff.session.setup.durationMinutes * 60000;
    final name = form.review.draftName ?? change.displayName;
    void select({String? groupId, AssistanceGroupDuty? duty, int? until}) {
      final group = groupId ?? change.groupId;
      final available = staff.groups[group]!.availableDuties;
      onChanged(
        name,
        group,
        AssistanceAssignGroupDuty(
          duty:
              duty ??
              (available.contains(decision.duty)
                  ? decision.duty
                  : available.first),
          expiresAt: until ?? decision.expiresAt,
        ),
      );
    }

    final times = <int>{
      if (end > staff.serverTime) end,
      for (final minutes in [30, 60])
        if (staff.serverTime + minutes * 60000 <= end + 14400000)
          staff.serverTime + minutes * 60000,
      decision.expiresAt,
    }.toList()..sort();
    return CatchFormScope(
      limits: {
        _StaffField.name: CatchContractConstraints
            .controlEventRehearsalCallablePayloadStaffDisplayName
            .limits,
      },
      child: CatchSection(
        children: [
          CatchTextField(
            key: const ValueKey('practice.staff.name'),
            field: _StaffField.name,
            label: l10n.hostEventRehearsalStaffName,
            mode: CatchTextFieldMode.name,
            value: name,
            onChanged: (name) => onChanged(name, change.groupId, decision),
          ),
          CatchChoiceField<String>(
            key: const ValueKey('practice.staff.group'),
            label: l10n.hostEventRehearsalStaffGroup,
            value: change.groupId,
            options: [
              for (final MapEntry(:key, :value) in staff.groups.entries)
                CatchSelectionMenuItem(value: key, label: value.label),
            ],
            onChanged: (id) => select(groupId: id),
          ),
          CatchChoiceField<AssistanceGroupDuty>(
            key: const ValueKey('practice.staff.duty'),
            label: l10n.hostEventRehearsalStaffDuty,
            help: assistanceGroupDutyBody(l10n, decision.duty),
            value: decision.duty,
            options: [
              for (final duty in staff.groups[change.groupId]!.availableDuties)
                CatchSelectionMenuItem(
                  value: duty,
                  label: assistanceGroupDutyLabel(l10n, duty),
                ),
            ],
            onChanged: (duty) => select(duty: duty),
          ),
          CatchChoiceField<int>(
            key: const ValueKey('practice.staff.until'),
            label: l10n.hostEventRehearsalStaffExpiry,
            value: decision.expiresAt,
            options: [
              for (final time in times)
                CatchSelectionMenuItem(
                  value: time,
                  label: time == end
                      ? l10n.hostEventRehearsalStaffEndOfEvent
                      : time == staff.serverTime + 1800000 ||
                            time == staff.serverTime + 3600000
                      ? l10n.hostEventRehearsalStaffMinutes(
                          minutes: (time - staff.serverTime) ~/ 60000,
                        )
                      : l10n.hostEventRehearsalStaffUntil(
                          time: AppTimeFormatters.time(
                            DateTime.fromMillisecondsSinceEpoch(time),
                          ),
                        ),
                ),
            ],
            onChanged: (time) => select(until: time),
          ),
        ],
      ),
    );
  }
}
