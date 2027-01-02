import 'dart:async';

import 'package:catch_host_app/live/assistance/event_assistance_group_staff_copy.dart'
    show assistanceGroupDutyLabel;
import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_staff_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_staff_sheet.dart';
import 'package:catch_host_app/live/rehearsal/widgets/event_rehearsal_commands_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_group_staff_change.dart';
import 'package:catch_live/domain/event_rehearsal_staff.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Made-up helpers for the practice: who looks after which group, and until
/// when. Each opens in a sheet to change or remove.
class EventRehearsalStaffSection extends ConsumerStatefulWidget {
  const EventRehearsalStaffSection({super.key, required this.sessionId});
  final String sessionId;

  @override
  ConsumerState<EventRehearsalStaffSection> createState() =>
      _EventRehearsalStaffSectionState();
}

class _EventRehearsalStaffSectionState
    extends ConsumerState<EventRehearsalStaffSection> {
  static const _most = 50;

  /// Why the last of them did not open.
  Object? _refused;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sessionId = widget.sessionId;
    final query = eventRehearsalAssistanceProvider(sessionId);
    final state = ref.watch(eventRehearsalStaffControllerProvider(sessionId));
    // On its way, unanswered, or refused after its sheet was closed.
    final waiting =
        state is RehearsalStaffForm &&
        {
          EventAssistancePhase.submitting,
          EventAssistancePhase.retryRequired,
          EventAssistancePhase.refreshRequired,
        }.contains(state.phase);
    final value = ref.watch(query);
    final pending = CatchLinkRow(
      key: const ValueKey('practice.staff.waiting'),
      title: l10n.eventAssistanceRuntimePending,
      onTap: () => unawaited(_show()),
    );
    if (waiting && catchAsyncStateFromAsyncValue(value).value == null) {
      return CatchSection(
        title: l10n.hostEventRehearsalStaffTitle,
        children: [pending],
      );
    }
    return CatchAsyncBoundary<RehearsalAssistanceReview>(
      value: value,
      initialLoadTimeout: null,
      onRetry: () => ref.read(query.notifier).reload(),
      loadingBuilder: (_) => CatchSection(
        title: l10n.hostEventRehearsalStaffTitle,
        more: CatchSectionMore(
          label: l10n.hostEventsStillLoading,
          status: CatchButtonStatus.loading,
          onPressed: () {},
        ),
        children: const [],
      ),
      errorBuilder: (_, error, _, retry) =>
          CatchLocalizedErrorBanner(error, onRetry: retry),
      builder: (context, review) {
        final staff = review.snapshot.staffReview;
        final canAssign = staff?.canAssign ?? false;
        return CatchSection(
          title: l10n.hostEventRehearsalStaffTitle,
          footer: EventRehearsalCommandsBody(
            body: canAssign
                ? l10n.hostEventRehearsalStaffBody
                : l10n.hostEventRehearsalStaffReadOnly,
            commands: [
              if (staff != null &&
                  canAssign &&
                  !waiting &&
                  staff.operators.length < _most)
                (
                  id: 'practice.staff.add',
                  label: l10n.hostEventRehearsalStaffAdd,
                  variant: CatchButtonVariant.secondary,
                  onPressed: () => unawaited(_open(review)),
                ),
            ],
            problem: switch (_refused) {
              null => null,
              final error => CatchLocalizedErrorBanner(error),
            },
          ),
          children: [
            if (waiting) pending,
            for (final operator
                in staff?.operators.values ?? const <RehearsalStaffOperator>[])
              for (final String? groupId in <String?>[
                ...operator.duties.keys,
                if (operator.duties.isEmpty) null,
              ])
                CatchPersonRow(
                  key: ValueKey('practice.staff.${operator.id}.$groupId'),
                  name: operator.displayName,
                  support: _duty(l10n, staff!, operator, groupId),
                  onTap: waiting || !canAssign && groupId == null
                      ? null
                      : () => unawaited(
                          _open(
                            review,
                            operatorId: operator.id,
                            groupId: groupId,
                          ),
                        ),
                ),
          ],
        );
      },
    );
  }

  String _duty(
    AppLocalizations l10n,
    RehearsalStaffReview staff,
    RehearsalStaffOperator operator,
    String? groupId,
  ) {
    if (groupId == null) return l10n.hostEventRehearsalStaffNoDuty;
    final duty = operator.duties[groupId]!;
    final group = staff.groups[groupId];
    final over =
        duty.expiresAt <= staff.serverTime ||
        duty.sourceHash != group?.sourceHash;
    final where = group?.label ?? l10n.hostEventRehearsalStaffFormerGroup;
    final until = over
        ? l10n.hostEventRehearsalStaffExpired
        : l10n.hostEventRehearsalStaffUntil(
            time: AppTimeFormatters.time(
              DateTime.fromMillisecondsSinceEpoch(duty.expiresAt),
            ),
          );
    return '$where · ${assistanceGroupDutyLabel(l10n, duty.duty)}\n$until';
  }

  /// Opens one duty, or a new helper. Where no job can be given anymore, or not
  /// in that group, the duty can only be taken away.
  Future<void> _open(
    RehearsalAssistanceReview review, {
    String? operatorId,
    String? groupId,
  }) async {
    final controller = ref.read(
      eventRehearsalStaffControllerProvider(widget.sessionId).notifier,
    );
    final staff = review.snapshot.staffReview!;
    try {
      if (staff.canAssign &&
          (groupId == null || staff.groups.containsKey(groupId))) {
        controller.configure(
          review,
          defaultName: context.l10n.hostEventRehearsalStaffDefaultName(
            number: staff.operators.length + 1,
          ),
          operatorId: operatorId,
          groupId: groupId,
        );
      } else {
        controller.open(review);
        controller.select(
          operatorId: operatorId!,
          displayName: staff.operators[operatorId]!.displayName,
          groupId: groupId!,
          decision: const AssistanceRemoveGroupDuty(),
        );
      }
    } on Object catch (error) {
      setState(() => _refused = error);
      return;
    }
    setState(() => _refused = null);
    await _show();
  }

  Future<void> _show() async {
    final controller = ref.read(
      eventRehearsalStaffControllerProvider(widget.sessionId).notifier,
    );
    await showCatchBottomSheet<void>(
      context: context,
      builder: (_) => EventRehearsalStaffSheet(sessionId: widget.sessionId),
    );
    // A save nobody has answered stays, and can be opened again.
    if (mounted) controller.close();
  }
}
