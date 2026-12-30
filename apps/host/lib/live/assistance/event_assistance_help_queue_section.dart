import 'package:catch_host_app/live/assistance/event_assistance_help_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_case.dart';
import 'package:catch_live/domain/event_assistance_case_managers.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

typedef EventAssistanceHelpItem = ({
  String id,
  String? displayName,
  AssistanceCaseCategory category,
  int receivedAt,
  AssistanceCaseAssignment? assignment,
  AssistanceCaseResolutionOutcome? resolution,
  bool sourceChanged,
});

EventAssistanceHelpItem liveHelpItem(AssistanceHostCase row) => (
  id: row.scope.caseId,
  displayName: row.displayName,
  category: row.category,
  receivedAt: row.receivedAt,
  assignment: switch (row) {
    AssistanceOpenHostCase(:final assignment) ||
    AssistanceClosedHostCase(:final assignment) => assignment,
    _ => null,
  },
  resolution: row is AssistanceClosedHostCase ? row.resolution.outcome : null,
  sourceChanged: row is AssistanceStaleHostCase,
);

/// Page controls and readable request records shared by live and practice.
class EventAssistanceHelpQueueSection extends StatelessWidget {
  const EventAssistanceHelpQueueSection({
    super.key,
    required this.items,
    required this.status,
    required this.onStatus,
    required this.onReview,
    required this.onReload,
    this.options,
    this.onPrevious,
    this.onNext,
    this.contextMessage,
    this.loading = false,
    this.error,
  });
  final List<EventAssistanceHelpItem> items;
  final AssistanceCaseStatus status;
  final AssistanceCaseManagerOptions? options;
  final ValueChanged<AssistanceCaseStatus> onStatus;
  final ValueChanged<String> onReview;
  final VoidCallback onReload;
  final VoidCallback? onPrevious, onNext;
  final String? contextMessage;

  /// This page of requests has not answered yet.
  final bool loading;

  /// This page of requests could not be read; [onReload] reads it again. Open
  /// and Handled stay, so the host can still look at the other list.
  final Object? error;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      gap: CatchStackGap.g16,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              l10n.eventAssistanceHelpBody,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
            if (contextMessage != null)
              CatchText(
                contextMessage!,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          wrap: true,
          children: [
            for (final choice in AssistanceCaseStatus.values)
              Semantics(
                selected: status == choice,
                child: CatchButton(
                  key: ValueKey('help.status.${choice.name}'),
                  label: choice == AssistanceCaseStatus.open
                      ? l10n.eventAssistanceHelpOpen
                      : l10n.eventAssistanceHelpHandled,
                  size: CatchButtonSize.sm,
                  variant: status == choice
                      ? CatchButtonVariant.primary
                      : CatchButtonVariant.secondary,
                  onPressed: () => onStatus(choice),
                ),
              ),
          ],
        ),
        if (error != null)
          CatchSection.failed(
            message: l10n.loadFailedHelpRequests,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onReload,
          )
        else if (loading)
          const CatchSection.loading(rows: 3)
        else
          CatchSection(
            whenEmpty: status == AssistanceCaseStatus.open
                ? CatchEmptyReason.allClear(title: l10n.emptyHelpOpenTitle)
                : CatchEmptyReason.fillsItself(
                    title: l10n.emptyHelpHandledTitle,
                  ),
            children: [
              for (final row in items)
                CatchIndexRow(
                  key: ValueKey('help.request.${row.id}'),
                  title:
                      row.displayName ?? l10n.eventAssistanceHelpUnknownGuest,
                  subtitle: helpCategoryLabel(l10n, row.category),
                  meta: helpReceivedLabel(context, row.receivedAt),
                  marker: row.resolution == null && row.assignment == null
                      ? CatchIndexRowTone.warning
                      : null,
                  footer: CatchStack(
                    direction: CatchStackDirection.row,
                    gap: CatchStackGap.g6,
                    wrap: true,
                    children: [
                      CatchBadge(
                        label: row.assignment != null
                            ? helpAssignmentLabel(
                                l10n,
                                row.assignment!,
                                options,
                              )
                            : row.sourceChanged
                            ? l10n.eventAssistanceHelpSourceChanged
                            : l10n.eventAssistanceHelpLegacy,
                      ),
                      if (row.resolution != null)
                        CatchBadge(
                          label:
                              row.resolution ==
                                  AssistanceCaseResolutionOutcome.resolved
                              ? l10n.eventAssistanceHelpResolved
                              : l10n.eventAssistanceHelpDeclined,
                          tone:
                              row.resolution ==
                                  AssistanceCaseResolutionOutcome.resolved
                              ? CatchBadgeTone.success
                              : CatchBadgeTone.neutral,
                        ),
                    ],
                  ),
                  end: const CatchRowEnd.opens(),
                  onTap: () => onReview(row.id),
                ),
            ],
          ),
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            if (!loading && error == null && items.isNotEmpty)
              CatchText(
                l10n.eventAssistanceHelpPageBody,
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g8,
              wrap: true,
              children: [
                if (onPrevious != null)
                  CatchButton(
                    label: l10n.eventAssistanceHelpPrevious,
                    variant: CatchButtonVariant.secondary,
                    size: CatchButtonSize.sm,
                    onPressed: onPrevious,
                  ),
                if (onNext != null)
                  CatchButton(
                    label: l10n.eventAssistanceHelpNext,
                    variant: CatchButtonVariant.secondary,
                    size: CatchButtonSize.sm,
                    onPressed: onNext,
                  ),
                if (!loading && error == null)
                  CatchButton(
                    label: l10n.eventAssistanceHelpReload,
                    variant: CatchButtonVariant.quiet,
                    size: CatchButtonSize.sm,
                    onPressed: onReload,
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
