import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/create/edit_event_screen.dart';
import 'package:catch_host_app/create/edit_event_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
    if (state.status == EditEventRouteStatus.ready) {
      return EditEventScreen(organizer: state.organizer!, event: state.event!);
    }
    final l10n = context.l10n;
    final Widget body = switch (state.status) {
      EditEventRouteStatus.loading => const CatchSkeleton.page(
        CatchSkeletonBlock.form,
      ),
      EditEventRouteStatus.error => CatchLocalizedErrorState(
        state.error!,
        context: AppErrorContext.event,
        title: l10n.loadFailedThisEvent,
        onRetry: () {
          ref.invalidate(uidProvider);
          ref.invalidate(watchOrganizerProvider(organizerId));
          ref.invalidate(watchEventProvider(eventId));
        },
      ),
      EditEventRouteStatus.notFound => CatchEmptyState.because(
        CatchEmptyReason.gone(
          title: l10n.emptyEventGoneTitle,
          message: l10n.emptyEventGoneBody,
          back: CatchEmptyAction(
            label: l10n.emptyEventGoneAction,
            onPressed: () => context.goNamed(Routes.hostEventsScreen.name),
          ),
        ),
        icon: CatchIcons.eventUnavailable,
      ),
      EditEventRouteStatus.unauthorized ||
      EditEventRouteStatus.ready => CatchEmptyState.because(
        CatchEmptyReason.locked(
          title: l10n.emptyEditEventNotYoursTitle,
          message: l10n.emptyEditEventNotYoursBody,
        ),
        icon: CatchIcons.locked,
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
        body: CatchPageBody.screen(child: body),
      ),
    );
  }
}
