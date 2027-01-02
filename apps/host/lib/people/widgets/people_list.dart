import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_host_app/people/parts/people_person_row.dart';
import 'package:catch_host_app/people/people_filter_labels.dart';
import 'package:catch_host_app/people/people_samples.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The people the search and filters hold, under a line that counts them and
/// names the filters in use, with the loading, error and empty states and Show more at the end. Shared by the
/// phone list and the list pane beside a person.
class HostPeopleList extends StatelessWidget {
  const HostPeopleList({
    super.key,
    required this.state,
    required this.kicker,
    required this.onOpenPerson,
    required this.onLoadMore,
    required this.onRetry,
    this.selectedContactId,
  });

  final HostPeopleState state;
  final String kicker;
  final ValueChanged<HostAudienceContact> onOpenPerson;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  /// The person open beside the list, highlighted.
  final String? selectedContactId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final heading = [
      kicker,
      if (state.filtersOn > 0) hostPeopleFiltersLabel(l10n, state),
    ].join(' · ');
    if (state.status == HostPeopleStatus.error) {
      return CatchErrorState(
        title: l10n.hostPeopleErrorTitle,
        message: l10n.hostPeopleErrorBody,
        retryLabel: l10n.hostPeopleRetry,
        onRetry: onRetry,
        mode: CatchErrorStateMode.inline,
      );
    }
    // Filters matched on the rows as they arrive may need several pages
    // before the first match.
    final loading =
        state.status == HostPeopleStatus.loading ||
        (state.people.isEmpty && state.loadingMore);
    final shown = loading ? hostPeopleSample : state;
    final section = CatchSection(
      kicker: heading,
      empty: shown.canLoadMore && shown.filtersOn > 0
          ? l10n.hostPeopleEmptySoFar
          : shown.search.trim().isNotEmpty
          ? l10n.hostPeopleEmptySearch
          : shown.filtersOn > 0
          ? l10n.hostPeopleEmptyFilters
          : l10n.hostPeopleEmpty,
      more: shown.canLoadMore
          ? CatchSectionMore(
              key: const ValueKey<String>('host-people-more'),
              label: shown.loadMoreError == null
                  ? l10n.hostPeopleShowMore
                  : l10n.hostPeopleRetry,
              status: shown.loadingMore
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              error: shown.loadMoreError == null
                  ? null
                  : l10n.hostPeopleMoreError,
              onPressed: onLoadMore,
            )
          : null,
      children: [
        for (final contact in shown.people)
          PeoplePersonRow(
            key: ValueKey<String>('host-people-row-${contact.contactId}'),
            contact: contact,
            selected: contact.contactId == selectedContactId,
            onTap: () => onOpenPerson(contact),
          ),
      ],
    );
    return loading ? CatchSkeleton.content(child: section) : section;
  }
}
