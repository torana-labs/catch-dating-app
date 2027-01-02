import 'package:catch_consumer_app/events/event_team_link_view_model.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/event_detail_body.dart';
import 'package:catch_pages/frame/routing/route_not_found_screen.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_scaffold.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Where an invite to a pair or team opens in the app:
/// `/events/<eventId>/?team=<entryId>`, the website's own address. It reads
/// the event, then goes to its page, so Back leads where it always does.
class EventTeamLinkScreen extends ConsumerWidget {
  const EventTeamLinkScreen({
    super.key,
    required this.eventId,
    required this.entryId,
  });

  final String eventId;

  /// The pair or team; null when the link carries none.
  final String? entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = eventTeamLinkProvider(eventId);
    ref.listen(link, (_, next) {
      final event = next.value;
      if (event == null) return;
      context.goNamed(
        Routes.eventDetailScreen.name,
        pathParameters: {'organizerId': event.organizerId, 'eventId': eventId},
        queryParameters: {AppDeepLinks.teamParam: ?entryId},
        extra: event,
      );
    });
    final read = ref.watch(link);
    // The event's own page in gray shapes, which the link goes on to.
    final opening = CatchScreen(
      topBar: CatchTopBar(
        variant: CatchRootScope.sizeClassOf(context) == CatchWindowSize.compact
            ? CatchTopBarVariant.subject
            : CatchTopBarVariant.tool,
        back: CatchTopBarBack(
          label: context.l10n.eventPageBack,
          onPressed: () => context.go(Routes.dashboardScreen.path),
        ),
      ),
      body: EventDetailLoadingBody(
        opening: catchAsyncStateFromAsyncValue(read).value,
      ),
    );
    return CatchAsyncBoundary<Event?>(
      value: read,
      errorContext: AppErrorContext.event,
      onRetry: () => ref.invalidate(link),
      loadingBuilder: (_) => opening,
      errorBuilder: (context, error, _, onRetry) => CatchLocalizedErrorScaffold(
        error,
        title: context.l10n.eventPageFailed,
        context: AppErrorContext.event,
        onRetry: onRetry,
        // A link opens with no page behind it, so home is the way on.
        actions: [
          CatchButton(
            label: context.l10n.sharedRouteNotFoundGoHome,
            variant: CatchButtonVariant.secondary,
            onPressed: () => context.go(Routes.dashboardScreen.path),
          ),
        ],
      ),
      builder: (_, event) =>
          event == null ? const RouteNotFoundScreen(isHostApp: false) : opening,
    );
  }
}
