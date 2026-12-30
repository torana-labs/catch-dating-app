part of 'host_router.dart';

typedef HostOrganizerRouteBuilder =
    Widget Function(
      BuildContext context,
      GoRouterState state,
      String organizerId,
    );

/// A route's builder for a screen that belongs to one organizer.
GoRouterWidgetBuilder hostOrganizerBuilder(HostOrganizerRouteBuilder builder) =>
    (context, state) => HostOrganizerRouteScreen(
      organizerId: state.uri.queryParameters['organizerId'],
      builder: (context, organizerId) => builder(context, state, organizerId),
    );

/// Builds a screen that belongs to one organizer.
///
/// The address names the organizer in its `organizerId` query. A link that
/// leaves it out, or leaves it empty, opens for the organizer the shell has
/// selected, so no screen is ever built for the empty id.
class HostOrganizerRouteScreen extends ConsumerWidget {
  const HostOrganizerRouteScreen({
    super.key,
    required this.organizerId,
    required this.builder,
  });

  final String? organizerId;
  final Widget Function(BuildContext context, String organizerId) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final named = organizerId?.trim();
    if (named != null && named.isNotEmpty) return builder(context, named);
    final read = ref.watch(hostOrganizerScopeProvider());
    final selected = read.scope?.organizer;
    if (selected != null) return builder(context, selected.id);
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: '',
          back: CatchTopBarBack(
            label: context.l10n.hostOrganizerBack,
            onPressed: () => hostWorkspaceBack(
              context,
              fallback: Routes.hostTodayScreen.path,
            ),
          ),
        ),
        body: HostOrganizerScopeBody(
          gap: read.gap,
          error: read.error,
          onRetry: () =>
              ref.read(hostOrganizerReadActionsProvider).retryScope(),
        ),
      ),
    );
  }
}
