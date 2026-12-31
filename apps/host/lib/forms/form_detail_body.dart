import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_forms/parts/host_form_response_row.dart';
import 'package:catch_host_app/forms/form_state.dart';
import 'package:catch_l10n/l10n.dart';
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

  /// Opens each question's answers counted; null hides it.
  final VoidCallback? onResults;

  /// Opens the form's fee payments; null hides it.
  final VoidCallback? onPayments;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final form = state.form;
    if (state.status == HostFormStatus.loading || form == null) {
      return CatchPageBody.screen(
        gap: CatchPageBodyGap.tight,
        children: [
          CatchSkeleton.content(
            child: CatchSection(
              children: [
                for (var index = 0; index < 3; index++)
                  const CatchIndexRow(
                    title: CatchSkeleton.samplePersonName,
                    subtitle: CatchSkeleton.sampleSupportingText,
                    end: CatchRowEnd.none(),
                    onTap: null,
                  ),
              ],
            ),
          ),
        ],
      );
    }
    final analytics = state.analytics;
    final consequences = state.consequences;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        if (analytics != null)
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
        CatchSection(
          title: l10n.hostFormsWaitingTitle,
          note: state.waiting.isEmpty
              ? null
              : l10n.hostFormsWaitingNote(count: state.waiting.length),
          empty: state.waitingPending ? null : l10n.hostFormsWaitingEmpty,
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
                      state.lettingIn.contains(entry.application?.applicationId)
                      ? null
                      : () => onLetIn(entry),
                ),
              ),
            if (form.submittedResponseCount > 0)
              CatchIndexRow(
                key: const ValueKey<String>('host-form-see-all'),
                title: l10n.hostFormsSeeAllAnswers(
                  count: form.submittedResponseCount,
                ),
                onTap: onSeeAll,
                density: CatchIndexRowSize.compact,
                end: const CatchRowEnd.opens(),
              ),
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
          ),
        if (onResults != null || onPayments != null)
          CatchSection(
            children: [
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
            ],
          ),
        CatchSection(
          title: l10n.hostFormsThenTitle,
          action: CatchSectionAction(
            label: l10n.hostFormsThenChange,
            onPressed: onChangeConsequences,
          ),
          empty: l10n.hostFormsThenEmpty,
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
      ],
    );
  }

  /// The waiting rows the page shows before See all.
  static const _waitingShown = 3;
}

/// The form's name with whether it takes answers, what it asks, and the two
/// things done with it: Share, or Publish for a draft, and Edit questions.
/// While the form is read the card holds only the page's title.
class HostFormTitleCard extends StatelessWidget {
  const HostFormTitleCard({
    super.key,
    required this.state,
    required this.onShare,
    required this.onEditQuestions,
    required this.onPublish,
  });

  final HostFormState state;
  final VoidCallback onShare;
  final VoidCallback onEditQuestions;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final form = state.form;
    if (form == null) return const CatchTitleCard();
    final labels = state.questionLabels;
    return CatchTitleCard(
      meta: CatchBadge(
        label: hostFormStatusText(l10n, form.status),
        tone: hostFormStatusTone(form.status),
        dot: form.status == HostFormLifecycleStatus.published,
      ),
      line: [
        labels.isEmpty
            ? l10n.hostFormsNoQuestions
            : l10n.hostFormsQuestionsLine(
                count: labels.length,
                labels: labels.join(', '),
              ),
        ?state.versionLine,
      ].join('\n'),
      actions: [
        if (state.isDraft)
          CatchButton(
            key: const ValueKey<String>('host-form-publish'),
            label: l10n.hostFormsPublish,
            status: state.busy
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: state.busy ? null : onPublish,
          )
        else
          CatchButton(
            key: const ValueKey<String>('host-form-share'),
            label: l10n.hostFormsShareForm,
            onPressed: onShare,
          ),
        CatchButton(
          key: const ValueKey<String>('host-form-edit-questions'),
          label: l10n.hostFormsEditQuestions,
          variant: CatchButtonVariant.secondary,
          onPressed: onEditQuestions,
        ),
      ],
    );
  }
}

/// The context line of a form's page: that it is a form, and where it opens.
String? hostFormContextLine(BuildContext context, HostFormState state) =>
    switch (state.form) {
      final form? => context.l10n.hostFormsFormKicker(
        placement: hostFormPlacementText(context.l10n, form.defaultTargetKind),
      ),
      null => null,
    };
