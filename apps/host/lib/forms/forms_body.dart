import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_forms/parts/host_form_row.dart';
import 'package:catch_host_app/forms/forms_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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
    required this.onClearFilters,
    required this.onRetry,
  });

  final HostFormsState state;
  final ValueChanged<HostFormSummary> onOpenForm;
  final VoidCallback onCreate;
  final VoidCallback onLoadMore;
  final ValueChanged<String> onSearch;

  /// Opens the filter sheet.
  final VoidCallback onFilters;

  /// Takes every filter off.
  final VoidCallback onClearFilters;

  /// Reads the forms again after a failure.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final search = state.search.trim();
    final Widget? message = switch (state.status) {
      HostFormsStatus.loading => null,
      HostFormsStatus.error => CatchLocalizedErrorState(
        state.error ?? StateError('Forms could not be read'),
        title: l10n.loadFailedYourForms,
        context: AppErrorContext.forms,
        onRetry: onRetry,
      ),
      HostFormsStatus.content when state.forms.isNotEmpty => null,
      HostFormsStatus.content when search.isNotEmpty => CatchEmptyState.because(
        key: const ValueKey<String>('host-forms-no-match'),
        CatchEmptyReason.noMatch(
          title: l10n.emptyFormsSearchWithNoMatchTitle(search: search),
          clear: CatchEmptyAction(
            label: l10n.emptyChatsSearchWithNoMatchAction,
            onPressed: () => onSearch(''),
          ),
        ),
        icon: CatchIcons.search,
      ),
      HostFormsStatus.content when state.narrowed => CatchEmptyState.because(
        key: const ValueKey<String>('host-forms-no-match'),
        CatchEmptyReason.noMatch(
          title: l10n.emptyFormsFiltersWithNoMatchTitle,
          clear: CatchEmptyAction(
            label: l10n.emptyResponsesFilterWithNoMatchAction,
            onPressed: onClearFilters,
          ),
        ),
        icon: CatchIcons.search,
      ),
      HostFormsStatus.content => CatchEmptyState.because(
        CatchEmptyReason.firstUse(
          title: l10n.hostFormsEmptyTitle,
          message: l10n.emptyFormsBody,
          action: CatchEmptyAction(
            label: l10n.hostFormsNewForm,
            onPressed: onCreate,
          ),
        ),
        icon: CatchIcons.document,
      ),
    };
    final newTotal = state.newResponseTotal;
    final takingAnswers = state.forms
        .where((form) => form.status == HostFormLifecycleStatus.published)
        .length;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      // Always given, so the search field keeps its place in the tree, and
      // the keyboard, when a message appears under it.
      body: message ?? const SizedBox.shrink(),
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
        if (state.status == HostFormsStatus.loading)
          const CatchSkeleton.page(CatchSkeletonBlock.rows),
        if (CatchFilled.of(state.forms) case final forms?) ...[
          CatchStack(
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
                      note: l10n.hostFormsStatOfForms(
                        count: state.forms.length,
                      ),
                    ),
                  ],
                ),
              CatchSection(
                title: switch (state.purpose) {
                  final purpose? => hostFormKindPlural(l10n, purpose),
                  null => l10n.hostFormsYourForms,
                },
                children: [
                  for (final form in forms)
                    HostFormRow(
                      key: ValueKey<String>('host-forms-row-${form.formId}'),
                      form: form,
                      newCount: state.newResponseCounts[form.formId] ?? 0,
                      onTap: () => onOpenForm(form),
                    ),
                ],
              ),
            ],
          ),
          if (state.loadMoreError != null)
            CatchSection.failed(
              message: l10n.loadFailedMoreForms,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onLoadMore,
            )
          else if (state.canLoadMore || state.loadingMore)
            CatchButton(
              label: l10n.hostFormsLoadMore,
              variant: CatchButtonVariant.secondary,
              status: state.loadingMore
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              fullWidth: true,
              onPressed: state.loadingMore ? null : onLoadMore,
            ),
        ],
      ],
    );
  }
}
