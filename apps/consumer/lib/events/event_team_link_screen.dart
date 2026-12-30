import 'package:catch_consumer_app/events/event_team_link_view_model.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/frame/routing/route_loading_screen.dart';
import 'package:catch_pages/frame/routing/route_not_found_screen.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_scaffold.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_platform/routing/route_contract.dart';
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
    return CatchAsyncBoundary<Event?>(
      value: ref.watch(link),
      onRetry: () => ref.invalidate(link),
      errorBuilder: (context, error, _, retry) => CatchLocalizedErrorScaffold(
        error,
        title: context.l10n.loadFailedThisEvent,
        context: AppErrorContext.event,
        onRetry: retry,
      ),
      loadingBuilder: (_) => const RouteLoadingScreen(isHostApp: false),
      builder: (_, event) => event == null
          ? const RouteNotFoundScreen(isHostApp: false)
          : const RouteLoadingScreen(isHostApp: false),
    );
  }
}
