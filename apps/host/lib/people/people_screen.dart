import 'dart:async';

import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_host_app/forms/forms_screen.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/organizer/locked_body.dart';
import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/duplicates/duplicates_controller.dart';
import 'package:catch_host_app/people/duplicates/duplicates_screen.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/host_audience_view.dart';
import 'package:catch_host_app/people/host_customers_controller.dart';
import 'package:catch_host_app/people/messages_menu.dart';
import 'package:catch_host_app/people/messages_screen.dart';
import 'package:catch_host_app/people/people_body.dart';
import 'package:catch_host_app/people/people_controller.dart';
import 'package:catch_host_app/people/people_desktop_body.dart';
import 'package:catch_host_app/people/people_filter_sheet.dart';
import 'package:catch_host_app/people/people_menu.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_host_app/people/person_actions.dart';
import 'package:catch_host_app/people/person_controller.dart';
import 'package:catch_host_app/people/person_screen.dart';
import 'package:catch_host_app/people/saved_group_controller.dart';
import 'package:catch_host_app/people/widgets/people_scope_body.dart';
import 'package:catch_host_app/people/widgets/people_text_sheet.dart';
import 'package:catch_host_app/people/widgets/person_menu.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer_permissions.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/routing/route_view.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The People tab: one screen with three views, People, Messages and Forms.
///
/// It resolves the organizer once for every view and draws one header and
/// one switcher ([CatchViewScreen]). The view lives in the route as `view`
/// on the audience route, so switching never navigates to another page;
/// views already shown keep their filters, search and scroll. Each view
/// reads only its own data, and only once it is shown.
///
/// People: everyone who has come to or followed the organizer, filtered by
/// the projection's segments and saved groups; on an expanded window the
/// list sits beside the person it selects. This screen keeps its filter,
/// search, selection and export, so the header's actions can use them.
class HostPeopleScreen extends ConsumerStatefulWidget {
  const HostPeopleScreen({
    super.key,
    this.initialOrganizerId,
    this.view = HostAudienceView.people,
    this.initialContactId,
    this.initialFilter = HostPeopleFilter.everyone,
    this.threadId,
    this.threadScope,
    this.messagesScope,
    this.messagesSegment = HostInboxAudienceSegment.booked,
    this.now,
  });

  final String? initialOrganizerId;

  /// The view the route names; views the switcher does not show open
  /// People.
  final HostAudienceView view;

  /// A person to select in the list pane on an expanded window.
  final String? initialContactId;

  /// The People filter the link asks for.
  final HostPeopleFilter initialFilter;

  /// Messages: the conversation open beside the list on a wider window,
  /// and the scope it is read in.
  final String? threadId;
  final HostInboxScope? threadScope;

  /// Messages: the scope and segment the list opens on.
  final HostInboxScope? messagesScope;
  final HostInboxAudienceSegment messagesSegment;

  /// A fixed clock for previews and tests; null follows the app clock.
  final DateTime? now;

  @override
  ConsumerState<HostPeopleScreen> createState() => _HostPeopleScreenState();
}

class _HostPeopleScreenState extends ConsumerState<HostPeopleScreen> {
  late HostPeopleFilter _filter = widget.initialFilter;
  Set<HostAudienceSegment> _more = const {};
  Set<String> _tagIds = const {};
  String _search = '';

  /// An export is being prepared or shared.
  bool _exporting = false;
  late String? _selectedContactId = widget.initialContactId;

  @override
  Widget build(BuildContext context) {
    return CatchRoot(
      // The size class is read below the root that measures the window.
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          final expanded =
              CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded;
          final scope = ref.watch(
            hostPeopleOrganizerProvider(widget.initialOrganizerId),
          );
          final organizer = scope.organizer;
          final uid = scope.uid;
          final member = organizer == null || uid == null
              ? null
              : ref.watch(
                  organizerMemberProvider(
                    OrganizerTabRequest(organizer: organizer, uid: uid),
                  ),
                );
          // A host the owner has not let see guests keeps the tab and reads
          // who to ask. Nothing behind it is read.
          if (member != null && !member.has(OrganizerPermission.guests)) {
            return OrganizerLockedTabScreen(
              key: const ValueKey<String>('host-people-locked'),
              title: l10n.hostPeopleTitle,
              member: member,
              permission: OrganizerPermission.guests,
            );
          }
          final topBar = CatchTopBar(
            variant: CatchTopBarVariant.tabHome,
            title: l10n.hostPeopleTitle,
          );
          // Until the organizer is known each view shows where it stands
          // (loading, an error, no organizer), under the same header and
          // switcher, so nothing moves when the lists arrive.
          final ready = organizer != null && uid != null;
          final pending = ready
              ? null
              : HostPeopleScopeBody(
                  organizer: scope,
                  onRetry: () => ref
                      .read(hostPeopleReadActionsProvider)
                      .retryHostPeopleOrganizer(scope.uid),
                  onSignIn: () => context.go(Routes.authScreen.path),
                  onCreateOrganizer: () =>
                      context.pushNamed(Routes.hostCreateOrganizerScreen.name),
                );
          final organizerId = organizer?.id;
          final contacts = member?.has(OrganizerPermission.contacts) ?? false;
          final messages =
              member == null || member.has(OrganizerPermission.messages);
          void showView(HostAudienceView view) => switchRouteView(
            context,
            hostPeopleRouteView,
            view,
            also: {'organizerId': ?(organizerId ?? widget.initialOrganizerId)},
          );
          final peopleButton = organizerId == null || !contacts
              ? null
              : CatchTopBarButton(
                  key: const ValueKey<String>('host-people-add'),
                  label: l10n.hostPeopleAddPerson,
                  onPressed: () => unawaited(_add(organizerId)),
                );
          final peopleActions = [
            if (organizerId != null && contacts)
              HostPeopleMenu(
                key: const ValueKey<String>('host-people-menu'),
                onExport: _exporting
                    ? null
                    : () => unawaited(_export(organizerId)),
              ),
          ];
          final peopleBody =
              pending ??
              HostPeopleListBody(
                request: _request(organizerId!),
                expanded: expanded,
                selectedContactId: _selectedContactId,
                onFilters: () => unawaited(_openFilters(organizerId)),
                onClearFilters: () => setState(_clearFilters),
                onAddPerson: contacts
                    ? () => unawaited(_add(organizerId))
                    : null,
                onShareForm: () => showView(HostAudienceView.forms),
                onSearch: (value) => setState(() {
                  _search = value;
                  _selectedContactId = null;
                }),
                onSelectPerson: (contact) =>
                    setState(() => _selectedContactId = contact.contactId),
                onPersonRemoved: (removed, next) {
                  // Another person may be open by the time it saved.
                  if (!mounted || (_selectedContactId ?? removed) != removed) {
                    return;
                  }
                  setState(() => _selectedContactId = next);
                },
              );
          final messagesButton = organizerId == null || !messages
              ? null
              : CatchTopBarButton(
                  key: const ValueKey<String>('host-messages-compose'),
                  label: l10n.hostInboxNewMessage,
                  icon: CatchIcons.add,
                  onPressed: () => openHostSendChooser(context, organizerId),
                );
          final messagesActions = [
            if (organizerId != null && messages)
              HostMessagesMenu(organizerId: organizerId, now: widget.now),
          ];
          final messagesBody =
              pending ??
              (messages
                  ? null
                  : OrganizerLockedBody(
                      key: const ValueKey<String>('host-messages-locked'),
                      member: member,
                      permission: OrganizerPermission.messages,
                    )) ??
              HostMessagesInboxBody(
                organizerId: organizerId!,
                threadId: widget.threadId,
                threadScope: widget.threadScope,
                initialScope: widget.messagesScope,
                initialSegment: widget.messagesSegment,
                now: widget.now,
              );
          return CatchViewScreen<HostAudienceView>(
            key: const ValueKey<String>('host-people-screen'),
            topBar: topBar,
            label: l10n.hostPeopleViewsLabel,
            selected: widget.view.switchedView,
            onSelected: showView,
            views: [
              if (expanded && ready)
                CatchScreenView.fixed(
                  value: HostAudienceView.people,
                  label: l10n.hostPeopleViewPeople,
                  button: peopleButton,
                  actions: peopleActions,
                  body: peopleBody,
                )
              else
                CatchScreenView(
                  value: HostAudienceView.people,
                  label: l10n.hostPeopleViewPeople,
                  button: peopleButton,
                  actions: peopleActions,
                  body: peopleBody,
                ),
              if (ready && messages && HostMessagesInboxBody.splitOf(context))
                CatchScreenView.fixed(
                  value: HostAudienceView.messages,
                  label: l10n.hostPeopleViewMessages,
                  button: messagesButton,
                  actions: messagesActions,
                  body: messagesBody,
                )
              else
                CatchScreenView(
                  value: HostAudienceView.messages,
                  label: l10n.hostPeopleViewMessages,
                  button: messagesButton,
                  actions: messagesActions,
                  body: messagesBody,
                ),
              CatchScreenView(
                value: HostAudienceView.forms,
                label: l10n.hostPeopleViewForms,
                button:
                    organizerId == null ||
                        (widget.view == HostAudienceView.forms &&
                            uid != null &&
                            ref.watch(
                              hostHasNoFormsProvider(
                                uid: uid,
                                organizerId: organizerId,
                              ),
                            ))
                    ? null
                    : CatchTopBarButton(
                        key: const ValueKey<String>('host-forms-create'),
                        label: l10n.hostFormsNewForm,
                        onPressed: () => openHostNewForm(context, organizerId),
                      ),
                body:
                    pending ??
                    HostFormsDirectoryBody(uid: uid!, organizer: organizer!),
              ),
            ],
          );
        },
      ),
    );
  }

  void _clearFilters() {
    _filter = HostPeopleFilter.everyone;
    _more = const {};
    _tagIds = const {};
  }

  /// What the list asks for: the chosen filters and the search.
  HostPeopleRequest _request(String organizerId) => HostPeopleRequest(
    organizerId: organizerId,
    filter: _filter,
    more: _more,
    tagIds: _tagIds,
    search: _search,
  );

  /// The sheet reads the same list, so a tapped choice shows at once in it
  /// and behind it. A saved group closes the sheet and opens its page.
  Future<void> _openFilters(String organizerId) => showCatchBottomSheet<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (sheetContext, setSheetState) {
        void apply(VoidCallback change) {
          if (!mounted) return;
          setState(change);
          setSheetState(() {});
        }

        return Consumer(
          builder: (_, sheetRef, _) => HostPeopleFilterSheet(
            state: sheetRef.watch(
              hostPeopleControllerProvider(_request(organizerId)),
            ),
            onFilter: (filter) => apply(() => _filter = filter),
            onMore: (segment) => apply(() => _more = _toggled(_more, segment)),
            onTag: (tagId) => apply(() => _tagIds = _toggled(_tagIds, tagId)),
            onReset: () => apply(_clearFilters),
            onSaveAsGroup: () {
              Navigator.of(sheetContext).pop();
              if (!mounted) return;
              unawaited(_saveAsGroup(organizerId));
            },
            onOpenGroup: (group) {
              Navigator.of(sheetContext).pop();
              if (!mounted) return;
              unawaited(
                context.pushNamed(
                  Routes.hostSavedAudienceDetailScreen.name,
                  pathParameters: {'audienceId': group.audienceId},
                  queryParameters: {'organizerId': organizerId},
                ),
              );
            },
            onOpenRemoved: () {
              Navigator.of(sheetContext).pop();
              if (!mounted) return;
              unawaited(showHostRemovedPeople(context, organizerId));
            },
            onDone: () => Navigator.of(sheetContext).pop(),
          ),
        );
      },
    ),
  );

  /// Asks for a name, saves the filters in use as a group and opens its
  /// page. The sheet stays open until the save worked, so a failure keeps
  /// the name.
  Future<void> _saveAsGroup(String organizerId) async {
    final l10n = context.l10n;
    final filters = _request(organizerId).query;
    final requestId = newHostSavedGroupRequestId();
    String? audienceId;
    await showCatchBottomSheet<String>(
      context: context,
      builder: (_) => HostPeopleTextSheet(
        title: l10n.hostPeopleSaveFiltersTitle,
        fieldTitle: l10n.hostPeopleGroupName,
        placeholder: l10n.hostPeopleGroupNamePlaceholder,
        saveLabel: l10n.hostPeopleGroupSave,
        maxLength: 80,
        onSave: (name) async {
          try {
            final saved = await HostSavedGroupCommands.saveFiltersMutation.run(
              ref,
              (tx) => tx
                  .get(hostSavedGroupCommandsProvider)
                  .saveFilters(
                    organizerId: organizerId,
                    requestId: requestId,
                    name: name,
                    filters: filters,
                  ),
            );
            audienceId = saved.audienceId;
            return true;
          } on Object {
            // The mutation is watched for errors, which the list shows.
            return false;
          }
        },
      ),
    );
    final saved = audienceId;
    if (saved == null || !mounted) return;
    await context.pushNamed(
      Routes.hostSavedAudienceDetailScreen.name,
      pathParameters: {'audienceId': saved},
      queryParameters: {'organizerId': organizerId},
    );
  }

  /// Exports the people this list shows (the chosen filter and the search)
  /// as a CSV through the existing contact export, and shares the file. The
  /// commands are read before anything is awaited.
  Future<void> _export(String organizerId) async {
    if (_exporting) return;
    final l10n = context.l10n;
    final customers = ref.read(hostCustomersControllerProvider);
    final share = ref.read(externalShareControllerProvider);
    final query = _request(organizerId).query;
    setState(() => _exporting = true);
    try {
      // provider-graph: ownership-widget-async:_HostPeopleScreenState._export:await:hostCustomersControllerProvider.exportCustomers watch CAT156 -- Export runs the existing contact export and shares the file; the screen holds only its local exporting flag. Move the flag into a mutation in the CAT156 migration.
      final export = await customers.exportCustomers(
        organizerId: organizerId,
        query: query,
      );
      // provider-graph: ownership-widget-async:_HostPeopleScreenState._export:await:externalShareControllerProvider.shareCsvFile watch CAT156 -- Sharing the exported file through the platform share sheet; mechanical.
      await share.shareCsvFile(
        csv: export.csv,
        fileName: export.fileName,
        subject: l10n.hostsHostAudienceExportSubject,
        text: export.truncated
            ? l10n.hostsHostAudienceExportTruncated
            : l10n.hostsHostAudienceExportCount(count: export.rowCount),
      );
    } on Object catch (error) {
      if (mounted) {
        showCatchNoticeError(
          context,
          error,
          errorContext: AppErrorContext.customer,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _add(String organizerId) async {
    final created = await context.pushNamed<Object?>(
      Routes.hostAddCustomerScreen.name,
      queryParameters: {'organizerId': organizerId},
    );
    if (!mounted || created == null) return;
    ref
        .read(hostPeopleReadActionsProvider)
        .retryHostPeopleReads(_request(organizerId));
  }
}

/// [chosen] with [item] put in, or taken out if it was there.
Set<T> _toggled<T>(Set<T> chosen, T item) =>
    chosen.contains(item) ? ({...chosen}..remove(item)) : {...chosen, item};

/// The People view's list: on a phone the search and the people, each
/// opening on their own page; on an expanded window the list beside the
/// person it selects. It watches only People's reads, so they start when
/// the view is first shown.
class HostPeopleListBody extends ConsumerWidget {
  const HostPeopleListBody({
    super.key,
    required this.request,
    required this.expanded,
    required this.selectedContactId,
    required this.onFilters,
    required this.onClearFilters,
    required this.onAddPerson,
    required this.onShareForm,
    required this.onSearch,
    required this.onSelectPerson,
    required this.onPersonRemoved,
  });

  /// The organizer, and the filters and search in use.
  final HostPeopleRequest request;
  final bool expanded;
  final String? selectedContactId;

  /// Opens the filter sheet, from the search field.
  final VoidCallback onFilters;

  /// Takes every filter off.
  final VoidCallback onClearFilters;

  /// Adds somebody by hand; null for a teammate who may not see how to
  /// reach people.
  final VoidCallback? onAddPerson;

  /// Opens Forms.
  final VoidCallback onShareForm;
  final ValueChanged<String> onSearch;
  final ValueChanged<HostAudienceContact> onSelectPerson;

  /// The person shown beside the list was removed; the next one to show is
  /// somebody else, as the list may still hold them for a moment.
  final void Function(String removed, String? next) onPersonRemoved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [HostPeopleCommands.messageMutation],
      errorContext: AppErrorContext.chat,
    );
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        HostDuplicateCommands.undoMutation,
        HostCustomersController.noteEditMutation,
        HostCustomersController.callMutation,
        HostCustomersController.detailsMutation,
        HostCustomersController.removeMutation,
        HostCustomersController.restoreMutation,
        HostPeopleCommands.noteMutation,
        HostAudienceController.prepareManualSendMutation,
        HostPeopleCommands.tagsMutation,
        HostSavedGroupCommands.saveFiltersMutation,
      ],
      errorContext: AppErrorContext.organizer,
    );
    final organizerId = request.organizerId;
    final state = ref.watch(hostPeopleControllerProvider(request));
    void loadMore() => unawaited(
      ref.read(hostPeopleDirectoryProvider(request).notifier).loadMore(),
    );
    // Comparing two people shows how to reach both.
    final contacts = ref.watch(
      hostCanProvider(organizerId, OrganizerPermission.contacts),
    );
    final duplicates = contacts
        ? ref.watch(hostPeopleDuplicateSummaryProvider(organizerId))
        : null;
    void openDuplicates() => context.pushNamed(
      Routes.hostPeopleDuplicatesScreen.name,
      queryParameters: {'organizerId': organizerId},
    );
    void createEvent() => context.pushNamed(
      Routes.hostCreateEventScreen.name,
      pathParameters: {'organizerId': organizerId},
    );
    void retryDuplicates() => ref
        .read(hostDuplicatesReadActionsProvider)
        .retryHostDuplicates(organizerId);
    if (!expanded) {
      return HostPeopleBody(
        state: state,
        onRetryDuplicates: retryDuplicates,
        onClearFilters: onClearFilters,
        onAddPerson: onAddPerson,
        onShareForm: onShareForm,
        onCreateEvent: createEvent,
        duplicates: duplicates,
        onOpenDuplicates: openDuplicates,
        onSearch: onSearch,
        onFilters: onFilters,
        onOpenPerson: (contact) => context.pushNamed(
          Routes.hostCustomerDetailScreen.name,
          pathParameters: {'contactId': contact.contactId},
          queryParameters: {'organizerId': organizerId},
          extra: contact.displayName,
        ),
        onLoadMore: loadMore,
        onRetry: () => ref
            .read(hostPeopleReadActionsProvider)
            .retryHostPeopleReads(request),
      );
    }
    final selectedId = selectedContactId ?? state.people.firstOrNull?.contactId;
    final person = selectedId == null
        ? null
        : ref.watch(hostPersonControllerProvider(organizerId, selectedId));
    final detail = person?.detail;
    return HostPeopleDesktopBody(
      state: state,
      selectedContactId: selectedId,
      person: person,
      personMenu: detail == null
          ? null
          : HostPersonMenu(
              detail: detail,
              contacts: contacts,
              removing: ref
                  .watch(HostCustomersController.removeMutation)
                  .isPending,
              onRemoved: () => onPersonRemoved(
                detail.contactId,
                state.people
                    .where((person) => person.contactId != detail.contactId)
                    .firstOrNull
                    ?.contactId,
              ),
            ),
      onEditNote: detail == null
          ? null
          : (note) => unawaited(editHostPersonNote(context, detail, note)),
      messaging: ref.watch(HostPeopleCommands.messageMutation).isPending,
      undoing: ref.watch(HostDuplicateCommands.undoMutation).isPending,
      duplicates: duplicates,
      onOpenDuplicates: openDuplicates,
      onSearch: onSearch,
      onFilters: onFilters,
      onSelectPerson: onSelectPerson,
      onMessagePerson: () {
        if (selectedId == null) return;
        unawaited(
          messageHostPerson(
            context,
            organizerId: organizerId,
            contactId: selectedId,
          ),
        );
      },
      onAddTag: () {
        final person = selectedId == null
            ? null
            : ref
                  .read(hostPersonControllerProvider(organizerId, selectedId))
                  .detail;
        if (person == null) return;
        unawaited(addHostPersonTag(context, person));
      },
      onRetryDuplicates: retryDuplicates,
      onClearFilters: onClearFilters,
      onAddPerson: onAddPerson,
      onShareForm: onShareForm,
      onCreateEvent: createEvent,
      onLoadMore: loadMore,
      onRetry: () =>
          ref.read(hostPeopleReadActionsProvider).retryHostPeopleReads(request),
      onRetryPerson: () {
        if (selectedId == null) return;
        ref
            .read(hostPersonReadActionsProvider)
            .refreshHostPerson(organizerId, selectedId);
      },
      onRetryPersonHistory: () {
        if (selectedId == null) return;
        ref
            .read(hostPersonReadActionsProvider)
            .retryHostPersonHistory(organizerId, selectedId);
      },
      onRetryPersonCalls: () {
        if (selectedId == null) return;
        ref
            .read(hostPersonReadActionsProvider)
            .retryHostPersonCalls(organizerId, selectedId);
      },
      onUndoMerge: (merge) => unawaited(
        confirmUndoHostMerge(context, organizerId: organizerId, merge: merge),
      ),
    );
  }
}

/// Where the People screen keeps its view: `view` on the audience route,
/// written on every switch. A switch keeps only the organizer, so a person
/// open beside the list closes.
const hostPeopleRouteView = RouteView<HostAudienceView>(
  key: 'view',
  values: HostAudienceView.values,
  keeps: {'organizerId'},
);

/// Asks what to send: a reply, an event announcement, a message to a saved
/// audience or a follower update.
void openHostSendChooser(BuildContext context, String organizerId) =>
    context.pushNamed(
      Routes.hostInboxScreen.name,
      queryParameters: {
        'organizerId': organizerId,
        'workspace': 'campaigns',
        'compose': 'choose',
      },
    );
