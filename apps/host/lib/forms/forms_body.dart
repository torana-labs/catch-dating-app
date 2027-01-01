import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_forms/parts/host_form_labels.dart';
import 'package:catch_host_app/forms/form_samples.dart';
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
    this.failed,
  });

  final HostFormsState state;
  final ValueChanged<HostFormSummary> onOpenForm;
  final VoidCallback onCreate;
  final VoidCallback onLoadMore;
  final ValueChanged<String> onSearch;

  /// Opens the filter sheet.
  final VoidCallback onFilters;

  /// Why there is nothing to show: the forms didn't load.
  final CatchData<HostFormsState>? failed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loading = state.status == HostFormsStatus.loading;
    final empty = state.forms.isEmpty && !state.canLoadMore;
    return CatchDataBody<HostFormsState>(
      // Nothing to search until there is a form.
      header: failed != null || !loading && empty && !state.narrowed
          ? null
          : CatchSearchField(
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
      data:
          failed ??
          (loading
              ? const CatchData.loading()
              : !empty
              ? CatchData.ready(state)
              : state.narrowed
              ? CatchData.empty(
                  CatchEmptyState(
                    key: const ValueKey<String>('host-forms-no-match'),
                    icon: CatchIcons.search,
                    title: l10n.hostFormsNoMatchTitle,
                    message: l10n.hostFormsNoMatchBody,
                  ),
                )
              : CatchData.empty(
                  CatchEmptyState(
                    icon: CatchIcons.document,
                    title: l10n.hostFormsEmptyTitle,
                    message: l10n.hostFormsEmptyBody,
                    actions: [
                      CatchButton(
                        label: l10n.hostFormsNewForm,
                        leading: CatchIcon(CatchIcons.add),
                        onPressed: onCreate,
                      ),
                    ],
                  ),
                )),
      sample: HostFormsState(
        status: HostFormsStatus.content,
        search: state.search,
        purpose: state.purpose,
        formStatus: state.formStatus,
        forms: hostFormsSample,
      ),
      sectionsBuilder: (state) {
        final newTotal = state.newResponseTotal;
        final failed = state.loadMoreError != null;
        return [
          if (!state.narrowed)
            CatchMetricSection(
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
                  value:
                      '${state.forms.where((form) => form.status == HostFormLifecycleStatus.published).length}',
                  note: l10n.hostFormsStatOfForms(count: state.forms.length),
                ),
              ],
            ),
          CatchSection(
            title: switch (state.purpose) {
              final purpose? => hostFormKindPlural(l10n, purpose),
              null => l10n.hostFormsYourForms,
            },
            more: state.canLoadMore || state.loadingMore || failed
                ? CatchSectionMore(
                    label: failed
                        ? l10n.sharedActionTryAgain
                        : l10n.hostFormsLoadMore,
                    error: failed ? l10n.hostFormsLoadMoreFailed : null,
                    status: state.loadingMore
                        ? CatchButtonStatus.loading
                        : CatchButtonStatus.idle,
                    onPressed: onLoadMore,
                  )
                : null,
            children: [
              for (final form in state.forms)
                CatchLinkRow(
                  key: ValueKey<String>('host-forms-row-${form.formId}'),
                  title: form.title,
                  support: _about(l10n, form),
                  value: switch (state.newResponseCounts[form.formId]) {
                    final count? when count > 0 => l10n.hostFormsRowNew(
                      count: count,
                    ),
                    _ => null,
                  },
                  onTap: () => onOpenForm(form),
                ),
            ],
          ),
        ];
      },
    );
  }

  /// What the form is, then how many answered and where it shows. Only a form
  /// that takes no answers says where it stands.
  static String _about(AppLocalizations l10n, HostFormSummary form) => [
    if (form.status != HostFormLifecycleStatus.published)
      hostFormStatusText(l10n, form.status),
    hostFormKindLabel(l10n, form.purpose),
    switch (form.status) {
      HostFormLifecycleStatus.draft => l10n.hostFormsRowDraft,
      HostFormLifecycleStatus.archived => l10n.hostFormsResponseCount(
        count: form.submittedResponseCount,
      ),
      _ => l10n.hostFormsRowSubtitle(
        count: form.submittedResponseCount,
        placement: hostFormPlacementText(l10n, form.defaultTargetKind),
      ),
    },
  ].join(' · ');
}
