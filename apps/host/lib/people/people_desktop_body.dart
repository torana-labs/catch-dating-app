import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/parts/people_duplicates_row.dart';
import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_host_app/people/widgets/people_list.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The People view on an expanded window: the list pane (search with
/// its Filter button, the kicker and selectable rows) beside the person it selects. The People
/// screen's header carries the title, Export and Add.
class HostPeopleDesktopBody extends StatelessWidget {
  const HostPeopleDesktopBody({
    super.key,
    required this.state,
    required this.person,
    required this.selectedContactId,
    required this.onSearch,
    required this.onFilters,
    required this.onSelectPerson,
    required this.onMessagePerson,
    required this.onAddTag,
    required this.onLoadMore,
    required this.onRetry,
    required this.onRetryPerson,
    required this.onRetryPersonHistory,
    this.messaging = false,
    this.undoing = false,
    this.personMenu,
    this.onEditNote,
    this.onUndoMerge,
    this.duplicates,
    this.onOpenDuplicates,
  });

  final HostPeopleState state;

  /// The selected person; null when nobody is selected yet.
  final HostPersonState? person;
  final String? selectedContactId;
  final ValueChanged<String> onSearch;

  /// Opens the filter sheet.
  final VoidCallback onFilters;
  final ValueChanged<HostAudienceContact> onSelectPerson;
  final VoidCallback onMessagePerson;
  final VoidCallback onAddTag;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;
  final VoidCallback onRetryPerson;

  /// Reads the selected person's messages and sources again.
  final VoidCallback onRetryPersonHistory;
  final bool messaging;

  /// A merge into the selected person is being undone.
  final bool undoing;

  /// The selected person's other actions, beside Message.
  final Widget? personMenu;

  /// Change the selected person's note.
  final ValueChanged<HostCustomerNote>? onEditNote;

  /// Undo one merge into the selected person.
  final ValueChanged<HostActiveContactMerge>? onUndoMerge;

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
    final list = CatchPane(
      child: CatchPageBody(
        child: CatchStack(
          gap: CatchStackGap.g16,
          children: [
            CatchSearchField(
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
              filterCount: state.filter == HostPeopleFilter.everyone ? 0 : 1,
              onFilter: onFilters,
            ),
            if ((duplicates, onOpenDuplicates) case (
              final summary?,
              final open?,
            ) when summary.visible)
              PeopleDuplicatesRow(summary: summary, onTap: open),
            HostPeopleList(
              state: state,
              kicker: state.search.trim().isEmpty
                  ? l10n.hostPeopleKickerPlain(
                      filter: hostPeopleFilterLabel(l10n, state.filter),
                    )
                  : hostPeopleKicker(l10n, numbers, state),
              selectedContactId: selectedContactId,
              onOpenPerson: onSelectPerson,
              onLoadMore: onLoadMore,
              onRetry: onRetry,
            ),
          ],
        ),
      ),
    );
    final selected = person;
    final detail = CatchPane(
      child: CatchPageBody(
        child: selected == null
            ? CatchEmptyState(
                icon: CatchIcons.people,
                title: l10n.hostPeopleNobodySelected,
              )
            : HostPersonBody(
                key: ValueKey<String?>('host-person-pane-$selectedContactId'),
                state: selected,
                pane: true,
                messaging: messaging,
                undoing: undoing,
                menu: personMenu,
                onEditNote: onEditNote,
                onUndoMerge: onUndoMerge,
                onMessage: onMessagePerson,
                onAddTag: onAddTag,
                onRetry: onRetryPerson,
                onRetryHistory: onRetryPersonHistory,
              ),
      ),
    );
    // Each pane keeps the page gutter on both sides of the divider.
    return CatchPaneLayout(
      pattern: CatchPaneLayoutMode.listDetail,
      children: [list, detail],
    );
  }
}
