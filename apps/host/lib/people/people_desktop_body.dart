import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_audience/domain/crm/host_customer_memory.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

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
    required this.onRetryPersonCalls,
    required this.onClearFilters,
    required this.onShareForm,
    required this.onCreateEvent,
    this.onAddPerson,
    this.messaging = false,
    this.undoing = false,
    this.personMenu,
    this.onEditNote,
    this.onUndoMerge,
    this.duplicates,
    this.onOpenDuplicates,
    this.onRetryDuplicates,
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

  /// Reads the calls logged with the selected person again.
  final VoidCallback onRetryPersonCalls;

  /// Takes every filter off.
  final VoidCallback onClearFilters;

  /// The ways to get the first people in; [onAddPerson] is null for a
  /// teammate who may not see how to reach people.
  final VoidCallback onShareForm;
  final VoidCallback onCreateEvent;
  final VoidCallback? onAddPerson;
  final bool messaging;

  /// A merge into the selected person is being undone.
  final bool undoing;

  /// The selected person's other actions, beside Message.
  final Widget? personMenu;

  /// Change the selected person's note.
  final ValueChanged<HostCustomerNote>? onEditNote;

  /// Undo one merge into the selected person.
  final ValueChanged<HostActiveContactMerge>? onUndoMerge;

  /// The Possible duplicates row; null for a teammate who may not review
  /// them.
  final HostPeopleDuplicateSummary? duplicates;
  final VoidCallback? onOpenDuplicates;
  final VoidCallback? onRetryDuplicates;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // With nobody to pick from there is no pane to pick for: the message has
    // the page.
    final alone =
        state.firstVisit ||
        (state.status == HostPeopleStatus.error && person == null);
    final list = CatchPane(
      child: HostPeopleBody(
        state: state,
        pane: !alone,
        selectedContactId: selectedContactId,
        duplicates: duplicates,
        onOpenDuplicates: onOpenDuplicates,
        onRetryDuplicates: onRetryDuplicates,
        onSearch: onSearch,
        onFilters: onFilters,
        onClearFilters: onClearFilters,
        onOpenPerson: onSelectPerson,
        onLoadMore: onLoadMore,
        onRetry: onRetry,
        onAddPerson: onAddPerson,
        onShareForm: onShareForm,
        onCreateEvent: onCreateEvent,
      ),
    );
    if (alone) {
      return CatchPaneLayout(
        pattern: CatchPaneLayoutMode.listDetail,
        children: [list],
      );
    }
    final selected = person;
    final reading =
        state.status == HostPeopleStatus.loading || state.loadingMore;
    final detail = CatchPane(
      child: CatchPageBody(
        child: selected == null
            // The first person is picked as soon as the list arrives. When a
            // search or filter matches nobody the list says so, and there is
            // nobody to pick.
            ? reading
                  ? const CatchSkeleton.page(CatchSkeletonBlock.detail)
                  : state.people.isEmpty
                  ? const SizedBox.shrink()
                  : CatchEmptyState.because(
                      CatchEmptyReason.pickOne(
                        title: l10n.emptyPeopleOnAWideScreenNobodyPickedTitle,
                      ),
                      icon: CatchIcons.people,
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
                onRetryCalls: onRetryPersonCalls,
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
