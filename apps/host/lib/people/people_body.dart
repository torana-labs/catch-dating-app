import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/parts/people_duplicates_row.dart';
import 'package:catch_host_app/people/parts/people_person_row.dart';
import 'package:catch_host_app/people/people_filter_labels.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The People list, in order: the search with its Filter button, the way to
/// possible duplicates, and the people under a line that counts them and names
/// the filters in use. It is the whole view on a phone, and the pane beside a
/// person on an expanded window.
class HostPeopleBody extends StatelessWidget {
  const HostPeopleBody({
    super.key,
    required this.state,
    required this.onSearch,
    required this.onFilters,
    required this.onOpenPerson,
    required this.onLoadMore,
    required this.onRetry,
    this.onAdd,
    this.onOpenRemoved,
    this.selectedContactId,
    this.duplicates,
    this.onOpenDuplicates,
  });

  final HostPeopleState state;
  final ValueChanged<String> onSearch;

  /// Opens the filter sheet.
  final VoidCallback onFilters;
  final ValueChanged<HostAudienceContact> onOpenPerson;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  /// Adds a person, from an empty list; null for a host who may not.
  final VoidCallback? onAdd;

  /// Opens the people removed from the list, from an empty one; otherwise the
  /// filter sheet does.
  final VoidCallback? onOpenRemoved;

  /// The person open beside the list, highlighted.
  final String? selectedContactId;

  /// The Possible duplicates row; null while the review is read.
  final HostPeopleDuplicateSummary? duplicates;
  final VoidCallback? onOpenDuplicates;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final failed = state.status == HostPeopleStatus.error;
    // Filters matched on the rows as they arrive may need several pages
    // before the first match.
    final loading =
        state.status == HostPeopleStatus.loading ||
        (state.people.isEmpty && state.loadingMore);
    final untouched = state.search.trim().isEmpty && state.filtersOn == 0;
    final nobody =
        untouched &&
        !failed &&
        !loading &&
        state.people.isEmpty &&
        !state.canLoadMore;
    final searching = state.search.trim().isNotEmpty;
    return CatchDataBody<HostPeopleState>(
      data: failed
          ? CatchData.failed(
              CatchErrorState(
                title: l10n.hostPeopleErrorTitle,
                message: l10n.hostPeopleErrorBody,
                retryLabel: l10n.hostPeopleRetry,
                onRetry: onRetry,
              ),
            )
          : loading
          ? const CatchData.loading()
          : nobody
          ? CatchData.empty(
              CatchEmptyState(
                icon: CatchIcons.people,
                title: l10n.hostPeopleEmptyTitle,
                message: l10n.hostPeopleEmptyBody,
                actions: [
                  if (onAdd case final add?)
                    CatchButton(
                      label: l10n.hostPeopleAddPerson,
                      onPressed: add,
                    ),
                  if (onOpenRemoved case final open?)
                    CatchButton(
                      label: l10n.hostPeopleRemovedTitle,
                      variant: CatchButtonVariant.secondary,
                      onPressed: open,
                    ),
                ],
              ),
            )
          : CatchData.ready(state),
      sample: hostPeopleSample,
      // With nothing to search there is no search: only why, and what to do.
      header: nobody || (failed && untouched)
          ? null
          : CatchSearchField(
              key: const ValueKey<String>('host-people-search'),
              value: state.search,
              placeholder: l10n.hostPeopleSearchPlain,
              semanticLabel: l10n.hostPeopleSearchLabel,
              onChanged: onSearch,
              filterCount: state.filtersOn,
              onFilter: onFilters,
            ),
      sectionsBuilder: (state) => [
        if ((duplicates, onOpenDuplicates) case (
          final summary?,
          final open?,
        ) when summary.visible)
          PeopleDuplicatesRow(summary: summary, onTap: open),
        CatchSection(
          title: [
            hostPeopleKicker(l10n, numbers, state),
            if (state.filtersOn > 0) hostPeopleFiltersLabel(l10n, state),
          ].join(' · '),
          empty: state.canLoadMore && state.filtersOn > 0
              ? l10n.hostPeopleEmptySoFar
              : searching
              ? l10n.hostPeopleEmptySearch
              : state.filtersOn > 0
              ? l10n.hostPeopleEmptyFilters
              : l10n.hostPeopleEmpty,
          more: state.canLoadMore
              ? CatchSectionMore(
                  key: const ValueKey<String>('host-people-more'),
                  label: state.loadMoreError == null
                      ? l10n.hostPeopleShowMore
                      : l10n.hostPeopleRetry,
                  status: state.loadingMore
                      ? CatchButtonStatus.loading
                      : CatchButtonStatus.idle,
                  error: state.loadMoreError == null
                      ? null
                      : l10n.hostPeopleMoreError,
                  onPressed: onLoadMore,
                )
              : null,
          children: [
            for (final contact in state.people)
              PeoplePersonRow(
                key: ValueKey<String>('host-people-row-${contact.contactId}'),
                contact: contact,
                selected: contact.contactId == selectedContactId,
                onTap: () => onOpenPerson(contact),
              ),
          ],
        ),
      ],
    );
  }
}
