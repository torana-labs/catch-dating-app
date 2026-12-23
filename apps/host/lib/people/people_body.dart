import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/parts/people_duplicates_row.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/widgets/people_list.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The People view on a phone, in order: the search with its Filter button,
/// the kicker for the list, which names the filter that is on, and the
/// people it holds.
class HostPeopleBody extends StatelessWidget {
  const HostPeopleBody({
    super.key,
    required this.state,
    required this.onSearch,
    required this.onFilters,
    required this.onOpenPerson,
    required this.onLoadMore,
    required this.onRetry,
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

  /// The Possible duplicates row; null while the review is read.
  final HostPeopleDuplicateSummary? duplicates;
  final VoidCallback? onOpenDuplicates;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final total = state.total;
    final filtersOn = state.filter == HostPeopleFilter.everyone ? 0 : 1;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchSearchField(
          key: const ValueKey<String>('host-people-search'),
          copy: catchSearchFieldCopy(l10n),
          value: state.search,
          contractExemption: 'Local People directory search query.',
          placeholder: total == null
              ? l10n.hostPeopleSearchPlain
              : l10n.hostPeopleSearch(count: numbers.format(total)),
          semanticLabel: l10n.hostPeopleSearchLabel,
          onChanged: onSearch,
          filterLabel: l10n.hostMessagesFilter,
          filterCount: filtersOn,
          filterSemanticLabel: filtersOn == 0
              ? null
              : l10n.hostMessagesFilterOn(count: filtersOn),
          onFilter: onFilters,
        ),
        if ((duplicates, onOpenDuplicates) case (
          final summary?,
          final open?,
        ) when summary.visible)
          PeopleDuplicatesRow(summary: summary, onTap: open),
        HostPeopleList(
          state: state,
          kicker: hostPeopleKicker(l10n, numbers, state),
          onOpenPerson: onOpenPerson,
          onLoadMore: onLoadMore,
          onRetry: onRetry,
        ),
      ],
    );
  }
}

/// The filter's name, on its row in the sheet and in the kicker.
String hostPeopleFilterLabel(AppLocalizations l10n, HostPeopleFilter filter) =>
    switch (filter) {
      HostPeopleFilter.everyone => l10n.hostPeopleFilterEveryone,
      HostPeopleFilter.regulars => l10n.hostPeopleFilterRegulars,
      HostPeopleFilter.newFaces => l10n.hostPeopleFilterNew,
      HostPeopleFilter.drifting => l10n.hostPeopleFilterDrifting,
    };

/// "Everyone · 1,284, most recent first", or the search being run.
String hostPeopleKicker(
  AppLocalizations l10n,
  NumberFormat numbers,
  HostPeopleState state,
) {
  final label = hostPeopleFilterLabel(l10n, state.filter);
  final count = state.matchCount;
  if (state.search.trim().isNotEmpty) {
    return l10n.hostPeopleKickerSearch(query: state.search.trim());
  }
  if (count == null) return l10n.hostPeopleKickerPlain(filter: label);
  return l10n.hostPeopleKicker(
    filter: label,
    count: state.atLeast
        ? l10n.hostPeopleCountAtLeast(count: numbers.format(count))
        : numbers.format(count),
  );
}
