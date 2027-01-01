import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_forms/parts/host_form_row.dart';
import 'package:catch_host_app/forms/forms_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The People tab's Forms view, in the same order as People: the search with
/// its Filter button, the new-response and taking-answers counts, then the
/// organizer's forms, newest first. Narrowed to some forms, the counts step
/// aside, as they are about every form.
class HostFormsBody extends StatelessWidget {
  const HostFormsBody({
    super.key,
    required this.state,
    required this.onOpenForm,
    required this.onCreate,
    required this.onLoadMore,
    required this.onSearch,
    required this.onFilters,
  });

  final HostFormsState state;
  final ValueChanged<HostFormSummary> onOpenForm;
  final VoidCallback onCreate;
  final VoidCallback onLoadMore;
  final ValueChanged<String> onSearch;

  /// Opens the filter sheet.
  final VoidCallback onFilters;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Widget forms;
    if (state.status == HostFormsStatus.loading) {
      final row = CatchIndexRow(
        title: l10n.hostFormsYourForms,
        subtitle: l10n.hostFormsKindApplication,
        meta: l10n.hostFormsStatusTakingAnswers,
        onTap: null,
        end: const CatchRowEnd.none(),
      );
      forms = CatchSkeleton.content(
        child: CatchSection(
          title: l10n.hostFormsYourForms,
          children: [row, row, row],
        ),
      );
    } else if (state.forms.isEmpty && state.narrowed) {
      forms = CatchEmptyState(
        key: const ValueKey<String>('host-forms-no-match'),
        icon: CatchIcons.search,
        title: l10n.hostFormsNoMatchTitle,
        message: l10n.hostFormsNoMatchBody,
      );
    } else if (state.forms.isEmpty) {
      forms = CatchEmptyState(
        icon: CatchIcons.document,
        title: l10n.hostFormsEmptyTitle,
        message: l10n.hostFormsEmptyBody,
        actions: [
          CatchButton(
            label: l10n.hostFormsNewForm,
            leading: CatchIcon(CatchIcons.add),
            size: CatchButtonSize.md,
            onPressed: onCreate,
          ),
        ],
      );
    } else {
      final newTotal = state.newResponseTotal;
      final takingAnswers = state.forms
          .where((form) => form.status == HostFormLifecycleStatus.published)
          .length;
      forms = CatchStack(
        gap: CatchStackGap.section,
        children: [
          if (!state.narrowed)
            CatchStack(
              direction: CatchStackDirection.row,
              equal: true,
              children: [
                CatchMetricTile.stat(
                  key: const ValueKey<String>('host-forms-stat-new'),
                  label: l10n.hostFormsStatNewResponses,
                  value: newTotal == null ? '—' : '$newTotal',
                  note: newTotal == null || newTotal == 0
                      ? null
                      : l10n.hostFormsStatAcrossForms(
                          count: state.formsWithNewResponses,
                        ),
                  noteTone: CatchMetricTileTone.success,
                ),
                CatchMetricTile.stat(
                  key: const ValueKey<String>('host-forms-stat-taking'),
                  label: l10n.hostFormsStatusTakingAnswers,
                  value: '$takingAnswers',
                  note: l10n.hostFormsStatOfForms(count: state.forms.length),
                ),
              ],
            ),
          CatchSection(
            title: switch (state.purpose) {
              final purpose? => hostFormKindPlural(l10n, purpose),
              null => l10n.hostFormsYourForms,
            },
            children: [
              for (final form in state.forms)
                HostFormRow(
                  key: ValueKey<String>('host-forms-row-${form.formId}'),
                  form: form,
                  newCount: state.newResponseCounts[form.formId] ?? 0,
                  onTap: () => onOpenForm(form),
                ),
            ],
          ),
        ],
      );
    }
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        // Nothing to search until there is a form.
        if (state.status == HostFormsStatus.loading ||
            state.forms.isNotEmpty ||
            state.narrowed)
          CatchSearchField(
            key: const ValueKey<String>('host-forms-search'),
            copy: catchSearchFieldCopy(l10n),
            value: state.search,
            contractExemption: 'Local Forms directory search query.',
            placeholder: l10n.hostFormsSearch,
            semanticLabel: l10n.hostFormsSearch,
            onChanged: onSearch,
            filterCount: state.filtersOn,
            onFilter: onFilters,
          ),
        forms,
        if (state.canLoadMore || state.loadingMore)
          CatchButton(
            label: l10n.hostFormsLoadMore,
            variant: CatchButtonVariant.secondary,
            status: state.loadingMore
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            fullWidth: true,
            onPressed: state.loadingMore ? null : onLoadMore,
          ),
        if (state.loadMoreError != null)
          CatchNotice.inline(
            body: l10n.hostFormsLoadMoreFailed,
            tone: CatchNoticeTone.danger,
            actions: [
              CatchNoticeAction.reload(
                label: l10n.hostFormsTryAgain,
                onPressed: onLoadMore,
              ),
            ],
          ),
      ],
    );
  }
}
