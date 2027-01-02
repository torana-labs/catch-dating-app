import 'package:catch_forms/domain/forms/host_form_export.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/domain/forms/host_response_query.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/form_samples.dart';
import 'package:catch_host_app/forms/host_form_response_query_controller.dart';
import 'package:catch_host_app/forms/host_response_export_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The most people one event offer goes to.
const hostResponsesQueryMostPicked = 25;

/// Filter by answers: how the last export went, the version it reads, the
/// order, the filter and picking several, then one row per answer.
class HostResponsesQueryBody extends StatelessWidget {
  const HostResponsesQueryBody({
    super.key,
    required this.view,
    required this.version,
    required this.sortLabel,
    required this.filterCount,
    required this.now,
    required this.onSort,
    required this.onFilter,
    required this.onRefresh,
    required this.onOpen,
    required this.onToggle,
    required this.onLoadMore,
    this.picking = false,
    this.onPicking,
    this.export,
    this.onExport,
    this.onRetryExport,
    this.onOpenExport,
  });

  final HostResponseQueryView view;

  /// The published version the answers belong to.
  final int version;
  final String sortLabel;

  /// How many conditions the applied filter holds.
  final int filterCount;

  /// The clock "2 days ago" reads from.
  final DateTime now;
  final VoidCallback onSort;
  final VoidCallback onFilter;
  final VoidCallback onRefresh;
  final ValueChanged<String> onOpen;
  final ValueChanged<String> onToggle;
  final VoidCallback onLoadMore;

  /// The rows are ticks, for an offer to everyone picked.
  final bool picking;

  /// Starts and stops picking; null hides it.
  final VoidCallback? onPicking;

  /// The last export of an applied filter; null hides how it went.
  final HostResponseExportView? export;
  final ValueChanged<HostFormExportFormat>? onExport;
  final VoidCallback? onRetryExport;
  final VoidCallback? onOpenExport;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loading =
        view.status == HostResponseQueryStatus.loading ||
        view.status == HostResponseQueryStatus.idle;
    final refresh = CatchButton(
      label: l10n.hostResponseQueryRefresh,
      onPressed: onRefresh,
    );
    CatchData<List<HostResponseQueryRow>> failed([String? why]) =>
        CatchData.failed(
          CatchErrorState(
            key: const ValueKey<String>('response-query-problem'),
            // A reason of its own stands, also while the phone is offline.
            icon: why == null ? null : CatchIcons.error,
            title: l10n.hostFormsResponsesLoadFailed,
            message: why,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRefresh,
          ),
        );
    return CatchDataBody<List<HostResponseQueryRow>>(
      header: CatchStack(
        children: [
          if (_exported(l10n) case (
            :final body,
            :final tone,
            :final action,
            :final onAction,
          ))
            CatchNotice.inline(
              key: const ValueKey<String>('response-export-status'),
              body: body,
              tone: tone,
              actions: [
                if (onAction != null)
                  CatchNoticeAction(label: action, onPressed: onAction),
              ],
            ),
          CatchText(
            l10n.hostResponseQueryVersionScope(version: version),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          CatchToolRow(
            children: [
              CatchToolButton(
                key: const ValueKey<String>('response-query-sort'),
                label: sortLabel,
                icon: CatchIcons.sort,
                onPressed: loading ? _wait : onSort,
              ),
              CatchToolButton(
                key: const ValueKey<String>('response-query-filter'),
                label: l10n.hostMessagesFilter,
                semanticsLabel: filterCount == 0
                    ? null
                    : '${l10n.hostMessagesFilter}, '
                          '${l10n.hostResponseQueryFilterCount(count: filterCount)}',
                icon: CatchIcons.filters,
                count: filterCount,
                onPressed: loading
                    ? _wait
                    : view.catalog.isEmpty
                    ? null
                    : onFilter,
              ),
              if (onPicking != null &&
                  (picking || view.availableIds.isNotEmpty))
                CatchToolButton(
                  key: const ValueKey<String>('response-query-pick'),
                  label: picking
                      ? l10n.hostSortPickDone
                      : l10n.hostSortPickSeveral,
                  icon: picking ? CatchIcons.close : CatchIcons.checklist,
                  count: picking ? 0 : view.selectedIds.length,
                  onPressed: onPicking,
                ),
            ],
          ),
        ],
      ),
      data: switch (view.status) {
        HostResponseQueryStatus.idle ||
        HostResponseQueryStatus.loading => const CatchData.loading(),
        HostResponseQueryStatus.ready => CatchData.ready(view.rows),
        HostResponseQueryStatus.empty => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.search,
            title: l10n.hostFormResponsesNoMatchesTitle,
            actions: [refresh],
          ),
        ),
        // Nothing broke: the answers moved on, or are no longer theirs to see.
        HostResponseQueryStatus.stale => CatchData.empty(
          CatchEmptyState(
            key: const ValueKey<String>('response-query-problem'),
            icon: CatchIcons.refresh,
            title: l10n.hostResponseQueryStale,
            actions: [refresh],
          ),
        ),
        HostResponseQueryStatus.permissionLost => CatchData.empty(
          CatchEmptyState(
            key: const ValueKey<String>('response-query-problem'),
            icon: CatchIcons.document,
            title: l10n.hostResponseQueryPermissionLost,
          ),
        ),
        HostResponseQueryStatus.budgetExceeded => failed(
          l10n.hostResponseQueryBudgetExceeded,
        ),
        HostResponseQueryStatus.failure => failed(),
      },
      sample: hostResponseQuerySample,
      sectionsBuilder: (rows) => [
        CatchSection(
          title: l10n.hostResponseQueryResultCount(count: view.total),
          action: CatchSectionAction(
            label: l10n.hostResponseQueryRefresh,
            onPressed: onRefresh,
          ),
          more: view.nextCursor == null
              ? null
              : CatchSectionMore(
                  key: const ValueKey<String>('response-query-more'),
                  label: view.error == null
                      ? l10n.hostFormsResponsesMore
                      : l10n.sharedActionTryAgain,
                  error: view.error == null
                      ? null
                      : l10n.hostFormsLoadMoreFailed,
                  status: view.loadingMore
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  onPressed: onLoadMore,
                ),
          children: [
            for (final row in rows)
              if (picking)
                CatchPersonRow.pick(
                  key: ValueKey<String>('query-response-${row.responseId}'),
                  name: row.identity.primaryLabel ?? l10n.hostFormsAnonymous,
                  badge: _badge(l10n, row),
                  support: hostFormAgo(l10n, row.submittedAt, now),
                  selected: view.selectedIds.contains(row.responseId),
                  onChanged: _canPick(row)
                      ? (_) => onToggle(row.responseId)
                      : null,
                )
              else
                CatchPersonRow(
                  key: ValueKey<String>('query-response-${row.responseId}'),
                  name: row.identity.primaryLabel ?? l10n.hostFormsAnonymous,
                  badge: _badge(l10n, row),
                  value: hostFormAgo(l10n, row.submittedAt, now),
                  selected: view.selectedIds.contains(row.responseId),
                  onTap: () => onOpen(row.responseId),
                ),
          ],
        ),
      ],
    );
  }

  /// How the last export went; null while there is nothing to say.
  ({String body, CatchNoticeTone tone, String action, VoidCallback? onAction})?
  _exported(AppLocalizations l10n) {
    final export = this.export;
    final format = export?.receipt?.format ?? export?.command?.format;
    final onExport = this.onExport;
    return switch (export?.status) {
      HostResponseExportStatus.preparing => (
        body: l10n.hostAudiencePreparingExport,
        tone: CatchNoticeTone.status,
        action: '',
        onAction: null,
      ),
      HostResponseExportStatus.pending => (
        body: l10n.hostFormExportStillPreparing,
        tone: CatchNoticeTone.status,
        action: l10n.sharedActionTryAgain,
        onAction: onRetryExport,
      ),
      // An earlier filter's file settles first; then this one can be made.
      HostResponseExportStatus.stale when export!.command != null => (
        body: l10n.hostFormExportStillPreparing,
        tone: CatchNoticeTone.status,
        action: l10n.sharedActionTryAgain,
        onAction: onRetryExport,
      ),
      HostResponseExportStatus.stale => (
        body: l10n.hostFormExportStale,
        tone: CatchNoticeTone.warning,
        action: l10n.hostResponseQueryRefresh,
        onAction: onRefresh,
      ),
      // Without a format nobody asked for a file: only the look for an
      // earlier one failed.
      HostResponseExportStatus.failure when format != null => (
        body: l10n.hostFormExportFailed,
        tone: CatchNoticeTone.danger,
        action: l10n.sharedActionTryAgain,
        onAction: onExport == null ? null : () => onExport(format),
      ),
      HostResponseExportStatus.ready
          when export!.receipt?.downloadUrl != null =>
        (
          body: l10n.hostFormExportReady,
          tone: CatchNoticeTone.success,
          action: l10n.hostFormExportOpen,
          onAction: onOpenExport,
        ),
      _ => null,
    };
  }

  /// Withdrawn answers say so.
  CatchIndexRowBadge? _badge(AppLocalizations l10n, HostResponseQueryRow row) =>
      row.status == HostFormResponseStatus.withdrawn
      ? CatchIndexRowBadge(label: l10n.hostFormResponsesWithdrawn)
      : null;

  /// One offer goes to so many people and no more.
  bool _canPick(HostResponseQueryRow row) =>
      view.availableIds.contains(row.responseId) &&
      (view.selectedIds.contains(row.responseId) ||
          view.selectedIds.length < hostResponsesQueryMostPicked);

  /// A tap while the answers are read does nothing; no button fades for it.
  static void _wait() {}
}
