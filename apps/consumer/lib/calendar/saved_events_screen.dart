import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/bookings.dart';
import 'package:catch_consumer_app/calendar/saved_events_body.dart';
import 'package:catch_consumer_app/calendar/saved_events_state.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizer_name_lookup.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Saved, opened from You and from Your plans: every event the guest saved.
///
/// It resolves who is signed in, watches their saves and the organizer
/// names behind them, and turns a tapped card into the event's page. A
/// failed name lookup leaves the cards on their places rather than
/// blocking the list.
class SavedEventsScreen extends ConsumerWidget {
  const SavedEventsScreen({super.key, this.referenceNow});

  /// The moment saves are split into coming and gone by; now by default.
  final DateTime? referenceNow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final uidState = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
    final uid = uidState.value;
    final savesState = catchAsyncStateFromAsyncValue(
      uid == null
          ? const AsyncData(<GuestEventCard>[])
          : ref.watch(watchSavedEventCardsProvider(uid)),
    );
    final cards = uidState.isLoading ? null : savesState.value;
    final saves = cards == null
        ? null
        : SavedEventsListState.from(cards, now: referenceNow ?? DateTime.now());
    final organizerIds = saves?.organizerIds.toSet() ?? const <String>{};
    final organizerNames = organizerIds.isEmpty
        ? null
        : catchAsyncStateFromAsyncValue(
            ref.watch(
              organizerNameLookupProvider(
                OrganizerNameLookupQuery(organizerIds),
              ),
            ),
          ).value;

    final CatchData<SavedEventsListState> data;
    if (uidState.hasError) {
      data = catchDataFailed(
        context,
        uidState.error!,
        failed: l10n.eventsSavedFailed,
        errorContext: AppErrorContext.auth,
        onRetry: () => ref.invalidate(uidProvider),
      );
    } else if (savesState.hasError && cards == null) {
      data = catchDataFailed(
        context,
        savesState.error!,
        failed: l10n.eventsSavedFailed,
        errorContext: AppErrorContext.event,
        onRetry: () => ref.invalidate(watchSavedEventCardsProvider(uid!)),
      );
    } else {
      data = saves == null ? const CatchData.loading() : CatchData.ready(saves);
    }

    final count = saves?.upcoming.length ?? 0;
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('saved-events-scroll-view'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.eventsSavedEventsScreenTitleSavedEvents,
          kicker: count == 0 ? null : l10n.eventsSavedCount(count: count),
          back: const CatchTopBarBack(),
        ),
        body: SavedEventsBody(
          data: data,
          onFindEvents: () => context.go(Routes.exploreScreen.path),
          organizerNames: organizerNames ?? const <String, String>{},
          onOpenEvent: (event) => context.pushNamed(
            Routes.savedEventDetailScreen.name,
            pathParameters: {
              'organizerId': event.organizerId,
              'eventId': event.eventId,
            },
          ),
        ),
      ),
    );
  }
}
