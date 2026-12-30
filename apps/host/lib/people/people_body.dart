import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/parts/people_duplicates_row.dart';
import 'package:catch_host_app/people/parts/people_person_row.dart';
import 'package:catch_host_app/people/people_filter_labels.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The People view, in order: the search with its Filter button, the kicker
/// for the list, which names the filters that are on, and the people it
/// holds, with Show more at the end. It is the whole page on a phone and the
/// list pane beside a person on an expanded window.
///
/// Until somebody is here the search gives way to the ways to start.
class HostPeopleBody extends StatelessWidget {
  const HostPeopleBody({
    super.key,
    required this.state,
    required this.onSearch,
    required this.onFilters,
    required this.onClearFilters,
    required this.onOpenPerson,
    required this.onLoadMore,
    required this.onRetry,
    required this.onShareForm,
    required this.onCreateEvent,
    this.onAddPerson,
    this.selectedContactId,
    this.pane = false,
    this.duplicates,
    this.onOpenDuplicates,
    this.onRetryDuplicates,
  });

  final HostPeopleState state;
  final ValueChanged<String> onSearch;

  /// Opens the filter sheet.
  final VoidCallback onFilters;

  /// Takes every filter off.
  final VoidCallback onClearFilters;
  final ValueChanged<HostAudienceContact> onOpenPerson;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  /// The ways to get the first people in.
  final VoidCallback onShareForm;
  final VoidCallback onCreateEvent;

  /// Null for a teammate who may not see how to reach people.
  final VoidCallback? onAddPerson;

  /// The person open beside the list, highlighted.
  final String? selectedContactId;

  /// Shown beside the selected person, not as the whole page.
  final bool pane;

  /// The Possible duplicates row; null for a teammate who may not review
  /// them.
  final HostPeopleDuplicateSummary? duplicates;
  final VoidCallback? onOpenDuplicates;
  final VoidCallback? onRetryDuplicates;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toLanguageTag(),
    );
    final total = state.total;
    final search = state.search.trim();
    final narrowed = search.isNotEmpty || state.filtersOn > 0;
    // Nothing shown yet, while more pages may still hold a match.
    final checking =
        state.status == HostPeopleStatus.ready &&
        state.people.isEmpty &&
        state.loadingMore;
    final loading = state.status == HostPeopleStatus.loading || checking;
    final addPerson = onAddPerson;
    final shareForm = CatchEmptyWay(
      key: const ValueKey<String>('host-people-way-form'),
      icon: CatchIcons.document,
      title: l10n.emptyPeopleWayShareAForm,
      message: l10n.emptyPeopleWayShareAFormBody,
      onTap: onShareForm,
    );
    final createEvent = CatchEmptyWay(
      key: const ValueKey<String>('host-people-way-event'),
      icon: CatchIcons.date,
      title: l10n.hostOrganizerTabNumbersNoneAction,
      message: l10n.emptyPeopleWayCreateAnEventBody,
      onTap: onCreateEvent,
    );
    final Widget? message = switch (state.status) {
      _ when loading => null,
      HostPeopleStatus.loading => null,
      HostPeopleStatus.error => CatchLocalizedErrorState(
        state.error ?? StateError('People could not be read'),
        title: l10n.hostPeopleErrorTitle,
        context: AppErrorContext.organizer,
        onRetry: onRetry,
      ),
      HostPeopleStatus.ready when state.people.isNotEmpty => null,
      // Filters match on the rows as they arrive, so it may take several
      // pages before the first match.
      HostPeopleStatus.ready when state.canLoadMore =>
        switch (state.loadMoreError) {
          final error? => CatchLocalizedErrorState(
            error,
            title: l10n.hostPeopleErrorTitle,
            context: AppErrorContext.organizer,
            onRetry: onLoadMore,
          ),
          null => CatchStatusState(
            icon: CatchIcons.people,
            title: l10n.emptyPeopleFiltersMoreToCheckTitle,
            message: l10n.emptyPeopleFiltersMoreToCheckBody,
            action: CatchEmptyAction(
              label: l10n.emptyPeopleFiltersMoreToCheckAction,
              onPressed: onLoadMore,
            ),
          ),
        },
      HostPeopleStatus.ready when search.isNotEmpty => CatchEmptyState.because(
        CatchEmptyReason.noMatch(
          title: l10n.emptyPeopleSearchWithNoMatchTitle(search: search),
          clear: CatchEmptyAction(
            label: l10n.emptyChatsSearchWithNoMatchAction,
            onPressed: () => onSearch(''),
          ),
        ),
        icon: CatchIcons.search,
      ),
      HostPeopleStatus.ready when narrowed => CatchEmptyState.because(
        CatchEmptyReason.noMatch(
          title: l10n.emptyPeopleFiltersWithNoMatchTitle,
          clear: CatchEmptyAction(
            label: l10n.emptyResponsesFilterWithNoMatchAction,
            onPressed: onClearFilters,
          ),
        ),
        icon: CatchIcons.search,
      ),
      HostPeopleStatus.ready => null,
    };
    final firstVisit = state.firstVisit;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      // Beside a person the list keeps the narrow gutter: the wide one is
      // for a whole page.
      padding: pane
          ? CatchInsets.pageBody.copyWith(top: CatchSpacing.screenPt)
          : null,
      lane: firstVisit ? CatchPageBodySize.reading : CatchPageBodySize.full,
      // Always given, so the search field keeps its place in the tree, and
      // the keyboard, when a message appears under it.
      body: message ?? const SizedBox.shrink(),
      children: [
        if (!firstVisit && (narrowed || state.status != HostPeopleStatus.error))
          CatchSearchField(
            key: const ValueKey<String>('host-people-search'),
            copy: catchSearchFieldCopy(l10n),
            value: state.search,
            contractExemption: 'Local People directory search query.',
            placeholder: total == null
                ? l10n.hostPeopleSearchPlain
                : l10n.hostPeopleSearch(
                    total: total,
                    count: numbers.format(total),
                  ),
            semanticLabel: l10n.hostPeopleSearchLabel,
            onChanged: onSearch,
            filterCount: state.filtersOn,
            onFilter: onFilters,
          ),
        if (state.people.isNotEmpty)
          if ((duplicates, onOpenDuplicates) case (
            final summary?,
            final open?,
          ) when summary.visible)
            PeopleDuplicatesRow(
              summary: summary,
              onTap: open,
              onRetry: onRetryDuplicates,
            ),
        if (loading) const CatchSkeleton.page(CatchSkeletonBlock.rows),
        if (firstVisit)
          CatchEmptyState.because(
            CatchEmptyReason.waysToStart(
              title: l10n.emptyPeopleTitle,
              message: l10n.emptyPeopleBody,
              waysTitle: addPerson == null
                  ? l10n.emptyGuestsOnAWideScreenWaysTitle
                  : l10n.emptyPeopleWaysTitle,
              first: addPerson == null
                  ? shareForm
                  : CatchEmptyWay(
                      key: const ValueKey<String>('host-people-way-add'),
                      icon: CatchIcons.person,
                      title: l10n.hostTodaySetupPeopleTitle,
                      message: l10n.emptyPeopleWayAddPeopleYouKnowBody,
                      onTap: addPerson,
                    ),
              second: addPerson == null ? createEvent : shareForm,
              others: [if (addPerson != null) createEvent],
            ),
            icon: CatchIcons.people,
          ),
        if (CatchFilled.of(state.people) case final people?) ...[
          CatchSection(
            kicker: [
              hostPeopleKicker(l10n, numbers, state),
              if (state.filtersOn > 0) hostPeopleFiltersLabel(l10n, state),
            ].join(' · '),
            children: [
              for (final contact in people)
                PeoplePersonRow(
                  key: ValueKey<String>('host-people-row-${contact.contactId}'),
                  contact: contact,
                  selected: contact.contactId == selectedContactId,
                  onTap: () => onOpenPerson(contact),
                ),
            ],
          ),
          if (state.canLoadMore && state.loadMoreError != null)
            CatchSection.failed(
              message: l10n.loadFailedMorePeople,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onLoadMore,
            )
          else if (state.canLoadMore)
            CatchButton(
              label: l10n.hostPeopleShowMore,
              variant: CatchButtonVariant.quiet,
              size: CatchButtonSize.sm,
              status: state.loadingMore
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: state.loadingMore ? null : onLoadMore,
            ),
        ],
      ],
    );
  }
}
