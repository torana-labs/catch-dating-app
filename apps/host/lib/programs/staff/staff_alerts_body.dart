import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_live_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where the alerts are: reading, showing, or unable to read.
enum StaffAlertsStatus { loading, content, error }

/// The Alerts segments.
enum StaffAlertsFilter { open, mine, done }

/// The alerts for the jobs this person holds (RbProgAlerts): Open, Mine
/// and Done, each row with the action it allows, and what raises one.
class StaffAlertsBody extends StatelessWidget {
  const StaffAlertsBody({
    super.key,
    required this.status,
    required this.onRetry,
    required this.filter,
    required this.onFilter,
    required this.onAction,
    this.board,
    this.error,
    this.busyAlertId,
  });

  final StaffAlertsStatus status;
  final ProgramLiveBoard? board;

  /// Why the alerts could not be read.
  final Object? error;
  final VoidCallback onRetry;
  final StaffAlertsFilter filter;
  final ValueChanged<StaffAlertsFilter> onFilter;
  final void Function(ProgramLiveAlert, ProgramAlertAction) onAction;

  /// The alert whose action is in flight; its button waits.
  final String? busyAlertId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (status) {
      case StaffAlertsStatus.loading:
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.rows),
        );
      case StaffAlertsStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            error ?? status,
            title: l10n.loadFailedYourAlerts,
            onRetry: onRetry,
          ),
        );
      case StaffAlertsStatus.content:
        break;
    }
    final loaded = board;
    final items = CatchFilled.of(
      switch (filter) {
            StaffAlertsFilter.open => loaded?.open,
            StaffAlertsFilter.mine => loaded?.mine,
            StaffAlertsFilter.done => loaded?.done,
          } ??
          const <ProgramLiveAlert>[],
    );
    final truncated = loaded?.truncated == true
        ? l10n.hostStaffAlertsTruncated
        : null;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      // Only Open says nothing needs this person: with nothing under Mine or
      // Done there may still be alerts waiting under Open.
      body: items != null
          ? null
          : CatchEmptyState.because(switch (filter) {
              StaffAlertsFilter.open => CatchEmptyReason.allClear(
                title: l10n.emptyLiveNeedsYouNowTitle,
                message: truncated,
              ),
              StaffAlertsFilter.mine => CatchEmptyReason.fillsItself(
                title: l10n.emptyStaffAlertsMineTitle,
                message: truncated,
              ),
              StaffAlertsFilter.done => CatchEmptyReason.fillsItself(
                title: l10n.emptyStaffAlertsDoneTitle,
                message: truncated,
              ),
            }, icon: CatchIcons.success),
      children: [
        CatchPageTabBar<StaffAlertsFilter>.segmented(
          selected: filter,
          label: l10n.hostStaffAlertsTitle,
          onChanged: onFilter,
          options: [
            for (final value in StaffAlertsFilter.values)
              CatchOption(
                value: value,
                label: switch (value) {
                  StaffAlertsFilter.open => l10n.hostStaffAlertsOpen(
                    count: loaded?.open.length ?? 0,
                  ),
                  StaffAlertsFilter.mine => l10n.hostStaffAlertsMine(
                    count: loaded?.mine.length ?? 0,
                  ),
                  StaffAlertsFilter.done => l10n.hostStaffAlertsDone(
                    count: loaded?.done.length ?? 0,
                  ),
                },
              ),
          ],
        ),
        if (items != null) ...[
          CatchSection(
            note: truncated,
            children: [
              for (final alert in items)
                StaffLiveAlertRow(
                  key: ValueKey<String>('staff-alert-${alert.alertId}'),
                  alert: alert,
                  busy: busyAlertId == alert.alertId,
                  onAction: (action) => onAction(alert, action),
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostStaffAlertsWhatTitle,
            dividers: CatchSectionPlacement.none,
            children: [
              CatchText(
                l10n.hostStaffAlertsWhatBody,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// One alert: its tone, title, when it was raised and who has it, with
/// Take it, Done or Reopen.
class StaffLiveAlertRow extends StatelessWidget {
  const StaffLiveAlertRow({
    super.key,
    required this.alert,
    required this.onAction,
    this.busy = false,
  });

  final ProgramLiveAlert alert;
  final ValueChanged<ProgramAlertAction>? onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final open = alert.state == ProgramAlertState.open;
    final action = !open
        ? ProgramAlertAction.reopen
        : alert.assignedToMe
        ? ProgramAlertAction.done
        : ProgramAlertAction.claim;
    final when = AppTimeFormatters.time(alert.createdAt);
    return CatchIndexRow(
      title: alert.title,
      onTap: null,
      marker: !open
          ? CatchIndexRowTone.neutral
          : switch (alert.severity) {
              ProgramAlertSeverity.urgent => CatchIndexRowTone.danger,
              ProgramAlertSeverity.warning => CatchIndexRowTone.warning,
              ProgramAlertSeverity.info => CatchIndexRowTone.info,
            },
      meta: alert.assigneeName == null || alert.assignedToMe
          ? '${AppTimeFormatters.shortWeekday(alert.createdAt)} $when'
          : l10n.hostStaffAlertsWith(name: alert.assigneeName!, time: when),
      end: CatchRowEnd.action(
        label: switch (action) {
          ProgramAlertAction.claim => l10n.hostStaffAlertsTake,
          ProgramAlertAction.done => l10n.hostStaffAlertsMarkDone,
          ProgramAlertAction.reopen => l10n.hostStaffAlertsReopen,
        },
        onPressed: busy || onAction == null ? null : () => onAction!(action),
      ),
    );
  }
}
