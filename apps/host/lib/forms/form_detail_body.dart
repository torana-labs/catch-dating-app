import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/form_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One form in board order: its status, name, version and questions, the
/// three funnel stats, the answers waiting for the host (or the latest
/// answer on a form nobody reviews), Results and Payments, what happens
/// when the host lets someone in, and Share and Edit questions.
class HostFormDetailBody extends StatelessWidget {
  const HostFormDetailBody({
    super.key,
    required this.state,
    required this.now,
    required this.onOpenResponse,
    required this.onLetIn,
    required this.onSeeAll,
    required this.onChangeConsequences,
    required this.onShare,
    required this.onEditQuestions,
    required this.onPublish,
    required this.onRetryAnalytics,
    required this.onRetryWaiting,
    required this.onRetryLatest,
    this.onResults,
    this.onPayments,
  });

  final HostFormState state;

  /// The clock a waiting answer's age reads from.
  final DateTime now;
  final ValueChanged<HostFormInboxEntry> onOpenResponse;
  final ValueChanged<HostFormInboxEntry> onLetIn;
  final VoidCallback onSeeAll;
  final VoidCallback onChangeConsequences;
  final VoidCallback onShare;
  final VoidCallback onEditQuestions;

  /// Publishes a draft; the form page offers it in place of Share.
  final VoidCallback onPublish;

  /// Read each part of the page again after it failed.
  final VoidCallback onRetryAnalytics;
  final VoidCallback onRetryWaiting;
  final VoidCallback onRetryLatest;

  /// Opens each question's answers counted; null hides it.
  final VoidCallback? onResults;

  /// Opens the form's fee payments; null hides it.
  final VoidCallback? onPayments;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final form = state.form;
    if (state.status == HostFormStatus.loading || form == null) {
      return const CatchPageBody.screen(
        child: CatchSkeleton.page(CatchSkeletonBlock.detail),
      );
    }
    final analytics = state.analytics;
    final labels = state.questionLabels;
    final consequences = state.consequences;
    // Every answer: the last row under the people waiting, or, with nobody
    // listed there, the first of the rows that open more.
    final seeAll = form.submittedResponseCount == 0
        ? null
        : CatchIndexRow(
            key: const ValueKey<String>('host-form-see-all'),
            title: l10n.hostFormsSeeAllAnswers(
              count: form.submittedResponseCount,
            ),
            onTap: onSeeAll,
            density: CatchIndexRowSize.compact,
            end: const CatchRowEnd.opens(),
          );
    final more = [
      if (state.waiting.isEmpty) ?seeAll,
      if (onResults != null)
        CatchIndexRow(
          key: const ValueKey<String>('host-form-results'),
          title: l10n.hostFormsAnalyticsAction,
          icon: CatchIcons.insights,
          onTap: onResults,
          density: CatchIndexRowSize.compact,
          end: const CatchRowEnd.opens(),
        ),
      if (onPayments != null)
        CatchIndexRow(
          key: const ValueKey<String>('host-form-payments'),
          title: l10n.hostFormPaymentsTitle,
          icon: CatchIcons.receipt,
          onTap: onPayments,
          density: CatchIndexRowSize.compact,
          end: const CatchRowEnd.opens(),
        ),
    ];
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchStack(
          gap: CatchStackGap.g6,
          children: [
            CatchStack(
              direction: CatchStackDirection.row,
              children: [
                CatchBadge(
                  label: hostFormStatusText(l10n, form.status),
                  tone: hostFormStatusTone(form.status),
                  dot: form.status == HostFormLifecycleStatus.published,
                ),
              ],
            ),
            CatchText(
              l10n.hostFormsFormKicker(
                placement: hostFormPlacementText(l10n, form.defaultTargetKind),
              ),
              variant: CatchTextVariant.labelKicker,
              tone: CatchTextTone.secondary,
            ),
            CatchText(form.title, variant: CatchTextVariant.pageTitle),
            if (labels.isNotEmpty)
              CatchText(
                l10n.hostFormsQuestionsLine(
                  count: labels.length,
                  labels: labels.join(', '),
                ),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
                maxLines: 2,
              ),
            if (state.versionLine case final line?)
              CatchText(
                line,
                key: const ValueKey<String>('host-form-version'),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
          ],
        ),
        if (labels.isEmpty)
          CatchSection(
            key: const ValueKey<String>('host-form-no-questions'),
            title: l10n.hostFormsQuestionsTitle,
            whenEmpty: CatchEmptyReason.firstUse(
              title: l10n.hostFormsNoQuestions,
              action: CatchEmptyAction(
                label: l10n.hostFormAddQuestion,
                onPressed: onEditQuestions,
              ),
            ),
            children: const [],
          ),
        if (state.analyticsFailed)
          CatchSection.failed(
            message: l10n.loadFailedYourNumbers,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetryAnalytics,
          )
        else if (state.analyticsPending)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            equal: true,
            children: [
              for (var tile = 0; tile < 3; tile++)
                CatchSkeleton.card(height: CatchLayout.skeletonTileHeight),
            ],
          )
        else if (analytics != null)
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            equal: true,
            children: [
              CatchMetricTile.stat(
                label: l10n.hostFormsStatOpened,
                value: '${analytics.opens}',
              ),
              CatchMetricTile.stat(
                label: l10n.hostFormsStatStarted,
                value: '${analytics.starts}',
                note: analytics.opens == 0
                    ? null
                    : l10n.hostFormsStatOfOpens(
                        percent: (analytics.starts * 100 / analytics.opens)
                            .round(),
                      ),
              ),
              CatchMetricTile.stat(
                label: l10n.hostFormsStatSent,
                value: '${analytics.submissions}',
                note: l10n.hostFormsStatFinished(
                  percent: (analytics.completionRate * 100).round(),
                ),
              ),
            ],
          ),
        if (state.letInFailed)
          CatchNotice.inline(
            body: l10n.hostFormsLetInFailed,
            tone: CatchNoticeTone.danger,
          ),
        if (state.waitingFailed)
          CatchSection.failed(
            title: l10n.hostFormsWaitingTitle,
            message: l10n.loadFailedWhoIsWaiting,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetryWaiting,
          )
        else if (state.waitingPending)
          CatchSection.loading(title: l10n.hostFormsWaitingTitle)
        else
          CatchSection(
            title: l10n.hostFormsWaitingTitle,
            note: state.waiting.isEmpty
                ? null
                : l10n.hostFormsWaitingNote(count: state.waiting.length),
            whenEmpty: CatchEmptyReason.allClear(
              title: l10n.hostApplicationsEmptyTitle,
            ),
            children: [
              for (final entry in state.waiting.take(_waitingShown))
                HostFormResponseRow(
                  key: ValueKey<String>('host-form-waiting-${entry.entryId}'),
                  entry: entry,
                  now: now,
                  onTap: () => onOpenResponse(entry),
                  action: CatchRowEndAction(
                    label: l10n.hostFormsLetIn,
                    onPressed:
                        state.lettingIn.contains(
                          entry.application?.applicationId,
                        )
                        ? null
                        : () => onLetIn(entry),
                  ),
                ),
              if (state.waiting.isNotEmpty) ?seeAll,
            ],
          ),
        if (state.latest case final latest?)
          CatchSection(
            key: const ValueKey<String>('host-form-latest'),
            title: l10n.hostAudienceLatestResponse,
            children: [
              HostFormResponseRow(
                entry: latest,
                now: now,
                onTap: () => onOpenResponse(latest),
              ),
            ],
          )
        else if (state.latestFailed)
          CatchSection.failed(
            title: l10n.hostAudienceLatestResponse,
            message: l10n.loadFailedResponses,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetryLatest,
          ),
        if (CatchFilled.of(more) case final rows?)
          CatchSection(children: [...rows]),
        CatchSection(
          title: l10n.hostFormsThenTitle,
          action: CatchSectionAction(
            label: l10n.hostFormsThenChange,
            onPressed: onChangeConsequences,
          ),
          whenEmpty: CatchEmptyReason.firstUse(
            title: l10n.emptyAFormWhenYouLetSomeoneInTitle,
            action: CatchEmptyAction(
              label: l10n.hostCreateAddStep,
              onPressed: onChangeConsequences,
            ),
          ),
          children: [
            for (final (index, kind) in consequences.indexed)
              CatchIndexRow(
                title: hostFormConsequenceText(l10n, kind),
                onTap: null,
                end: const CatchRowEnd.none(),
                density: CatchIndexRowSize.compact,
                leading: CatchMarker.number(index + 1),
              ),
          ],
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          gap: CatchStackGap.g8,
          equal: true,
          children: [
            if (state.isDraft)
              CatchButton(
                key: const ValueKey<String>('host-form-publish'),
                label: l10n.hostFormsPublish,
                fullWidth: true,
                status: state.busy
                    ? CatchButtonStatus.loading
                    : CatchButtonStatus.idle,
                onPressed: state.busy ? null : onPublish,
              )
            else
              CatchButton(
                key: const ValueKey<String>('host-form-share'),
                label: l10n.hostFormsShareForm,
                fullWidth: true,
                onPressed: onShare,
              ),
            CatchButton(
              key: const ValueKey<String>('host-form-edit-questions'),
              label: l10n.hostFormsEditQuestions,
              variant: CatchButtonVariant.secondary,
              fullWidth: true,
              onPressed: onEditQuestions,
            ),
          ],
        ),
      ],
    );
  }

  /// The waiting rows the page shows before See all.
  static const _waitingShown = 3;
}
