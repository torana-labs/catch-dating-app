part of 'host_router.dart';

/// One route index recipe, shared by the page a phone shows and the pane a wide
/// screen shows. [HostWorkspaceRouteBody.index] mounts whichever is in view, so
/// there is never a second index.
class HostWorkspaceIndexScreen extends StatelessWidget {
  const HostWorkspaceIndexScreen({
    super.key,
    required this.root,
    required this.uri,
    this.initialEvent,
    this.initialOrganizerId,
  });
  final Routes root;
  factory HostWorkspaceIndexScreen.route({
    Key? key,
    required Routes root,
    required GoRouterState state,
  }) => HostWorkspaceIndexScreen(
    key: key,
    root: root,
    uri: _hostWorkspaceUri(root, state),
    initialEvent: routeEventExtra(state),
    initialOrganizerId: _routeOrganizerIdExtra(state),
  );

  final Uri uri;
  final Event? initialEvent;
  final String? initialOrganizerId;

  /// The page this address shows: a tab's home, or one of the pages the tab
  /// opens by query. What is only selected on a page is not part of it.
  String get _id {
    final query = uri.queryParameters;
    return [
      root.name,
      ...switch (root) {
        Routes.hostOrganizerScreen => [
          query['editField'],
          query['tab'],
          query['agentId'],
        ],
        Routes.hostAudienceScreen when _isResponses => [
          HostAudienceView.responses.name,
          query['formId'],
        ],
        _ => const <String?>[],
      }.nonNulls,
    ].join('/');
  }

  bool get _isResponses =>
      hostAudienceViewFromName(uri.queryParameters['view']) ==
      HostAudienceView.responses;

  /// Where Back goes when a link opened this page with nothing beneath it.
  Uri get _parent {
    final organizerId = uri.queryParameters['organizerId'];
    Uri home(Routes route, [Map<String, String> query = const {}]) => Uri(
      path: route.path,
      queryParameters: {'organizerId': ?organizerId, ...query},
    );
    return switch (root) {
      Routes.hostInboxScreen => home(Routes.hostAudienceScreen, {
        'view': HostAudienceView.messages.name,
      }),
      Routes.hostAudienceScreen when _isResponses => home(root, {
        'view': HostAudienceView.forms.name,
      }),
      Routes.hostOrganizerScreen => home(root, {
        if (uri.queryParameters['agentId'] != null) 'tab': 'agents',
      }),
      _ => hostWorkspaceIndexUri(uri),
    };
  }

  @override
  Widget build(BuildContext context) => HostWorkspaceRouteBody.index(
    id: _id,
    onBack: () =>
        context.canPop() ? context.pop() : context.go(_parent.toString()),
    builder: (_) => _HostWorkspaceIndex(screen: this),
  );
}

/// The list a workspace opens on, or the page its address names.
class _HostWorkspaceIndex extends StatelessWidget {
  const _HostWorkspaceIndex({required this.screen});
  final HostWorkspaceIndexScreen screen;

  @override
  Widget build(BuildContext context) {
    final HostWorkspaceIndexScreen(
      :root,
      :uri,
      :initialEvent,
      :initialOrganizerId,
    ) = screen;
    final organizerId = uri.queryParameters['organizerId'];
    final eventId = uri.queryParameters['eventId'];
    return switch (root) {
      Routes.hostTodayScreen ||
      Routes.hostEventsScreen => HostNavigationWorkspace(
        spec: HostDirectoryWorkspace<({String organizerId, String eventId})>(
          index: root == Routes.hostTodayScreen
              ? HostTodayScreen(
                  initialOrganizerId: organizerId,
                  openRequests: uri.queryParameters['view'] == 'requests',
                )
              : HostEventsTabScreen(
                  initialOrganizerId: organizerId,
                  view: hostEventsViewFromName(uri.queryParameters['view']),
                ),
          selection: organizerId == null || eventId == null
              ? null
              : (organizerId: organizerId, eventId: eventId),
          unselected: CatchEmptyState(
            icon: CatchIcons.disclosure,
            title: context.l10n.coreCatchFieldVisiblecopySelect,
          ),
          onBack: () => context.go(hostWorkspaceIndexUri(uri).toString()),
          recordId: (_) => Routes.hostAppEventManageScreen.name,
          detailBuilder: (selection) => HostWorkspaceRouteBody(
            id: hostWorkspaceContentId(
              Routes.hostAppEventManageScreen.name,
              Routes.hostAppEventManageScreen.path,
              {
                'organizerId': selection.organizerId,
                'eventId': selection.eventId,
              },
            ),
            builder: (context) => HostEventManageRouteScreen(
              key: ValueKey('${selection.organizerId}/${selection.eventId}'),
              organizerId: selection.organizerId,
              eventId: selection.eventId,
              initialEvent: initialEvent,
              initialSection: switch (uri.queryParameters['section']) {
                'live' => HostEventManageSection.live,
                'report' => HostEventManageSection.report,
                'guests' => HostEventManageSection.guests,
                _ => HostEventManageSection.setup,
              },
            ),
          ),
        ),
      ),
      Routes.hostAudienceScreen
          when screen._isResponses && organizerId != null =>
        HostNavigationWorkspace(
          spec: HostDirectoryWorkspace<String>(
            index: hostAudienceScreenForUri(uri),
            selection: null,
            detailBuilder: (_) => const SizedBox.shrink(),
            unselected: CatchEmptyState(
              icon: CatchIcons.disclosure,
              title: context.l10n.coreCatchFieldVisiblecopySelect,
            ),
          ),
        ),
      // People, Messages and Forms are one screen with its own list and
      // detail; a pushed People destination takes the pane.
      Routes.hostAudienceScreen => HostNavigationWorkspace(
        spec: HostTaskWorkspace(content: hostPeopleScreenForUri(uri)),
      ),
      Routes.hostInboxScreen => HostNavigationWorkspace(
        spec: HostTaskWorkspace(
          content: hostMessagesScreenForUri(
            uri,
            initialOrganizerId: initialOrganizerId,
          ),
        ),
      ),
      // The rebuilt organizer screens sit in a task workspace so a pushed
      // organizer destination takes the pane, as the legacy screen did.
      // The page editor brings its own, with the guest page beside it.
      Routes.hostOrganizerScreen => switch (hostOrganizerScreenForUri(uri)) {
        final OrganizerPageEditScreen editor => editor,
        final content => HostNavigationWorkspace(
          spec: HostTaskWorkspace(content: content),
        ),
      },
      _ => throw StateError('Not a Host workspace root: $root'),
    };
  }
}
