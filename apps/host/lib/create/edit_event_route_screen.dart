import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_edit_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/create/edit_event_screen.dart';
import 'package:catch_host_app/create/edit_event_state.dart';
import 'package:catch_host_app/create/widgets/create_route_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The edit route: reads the signed-in host, the organizer and the event,
/// and opens [EditEventScreen] once the host is on the organizer's team.
/// A passed-in event shows while the event loads.
class EditEventRouteScreen extends ConsumerWidget {
  const EditEventRouteScreen({
    super.key,
    required this.organizerId,
    required this.eventId,
    this.initialEvent,
  });

  final String organizerId;
  final String eventId;
  final Event? initialEvent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = EditEventRouteState.resolve(
      uid: catchAsyncStateFromAsyncValue(ref.watch(uidProvider)),
      organizer: catchAsyncStateFromAsyncValue(
        ref.watch(watchOrganizerProvider(organizerId)),
      ),
      event: catchAsyncStateFromAsyncValue(
        ref.watch(watchEventProvider(eventId)),
      ),
      initialEvent: initialEvent,
    );
    // The form fills once, so it waits for what this phone kept. A failed
    // read opens the event as it is.
    final kept = catchAsyncStateFromAsyncValue(
      ref.watch(organizerEventEditsProvider(organizerId: organizerId)),
    );
    if (state.status == EditEventRouteStatus.ready && !kept.isLoading) {
      return EditEventScreen(
        organizer: state.organizer!,
        event: state.event!,
        kept: kept.value?[eventId],
      );
    }
    final l10n = context.l10n;
    final data = switch (state.status) {
      EditEventRouteStatus.loading ||
      EditEventRouteStatus.ready => const CatchData<Object?>.loading(),
      EditEventRouteStatus.error => catchDataFailed<Object?>(
        context,
        state.error!,
        failed: l10n.hostEventsWorkspaceErrorTitle,
        errorContext: AppErrorContext.event,
        onRetry: () {
          ref.invalidate(watchOrganizerProvider(organizerId));
          ref.invalidate(watchEventProvider(eventId));
        },
      ),
      EditEventRouteStatus.notFound => createRouteUnavailable(
        context,
        icon: CatchIcons.eventUnavailable,
        title: l10n.hostsEditHostedEventRouteScreenTitleEventNotFound,
        message: l10n.hostsEditHostedEventRouteScreenMessageThisHostedEventIs,
      ),
      EditEventRouteStatus.unauthorized => createRouteUnavailable(
        context,
        icon: CatchIcons.locked,
        title: l10n.hostsEditHostedEventRouteScreenTitleActionUnavailable,
        message: l10n.hostsEditHostedEventRouteScreenMessageYouCanEditOnly,
      ),
    };
    return CatchRoot(
      child: CatchScreen(
        key: ValueKey<String>('edit-event-route-${state.status.name}'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(label: l10n.hostEventsBack),
          title: l10n.hostsEditHostedEventScreenTitleEditEvent,
        ),
        body: CreateRouteBody(data: data),
      ),
    );
  }
}
