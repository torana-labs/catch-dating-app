import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/bookings.dart' show watchSavedEventCardsProvider;
import 'package:catch_consumer_app/calendar/saved_events_body.dart';
import 'package:catch_consumer_app/calendar/saved_events_screen.dart';
import 'package:catch_consumer_app/calendar/saved_events_state.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/guest_event_card.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/data/organizer_name_lookup.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/guest_event_cards.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import '../../support/widgetbook_harness.dart';
import 'fixtures.dart';
import 'preview.dart';

@widgetbook.UseCase(
  name: 'Saved states',
  type: SavedEventsScreen,
  path: '[Events]/Screens',
)
Widget savedEventsScreenStates(BuildContext context) {
  final savedEvents = widgetbookEventsAgendaEvents();
  final pastOnlyEvents = [
    widgetbookEventsPastEvent,
    widgetbookEventDetailFixture(
      id: 'widgetbook-saved-past-dinner',
      activityKind: ActivityKind.dinner,
      startTime: widgetbookEventsNow.subtract(
        const Duration(days: 3, hours: 2),
      ),
    ),
  ];
  return WidgetbookScrollCatalogFrame(
    title: 'SavedEventsScreen',
    catalogId: 'screen.events.saved',
    children: [
      WidgetbookPageStateCard(
        label: 'empty signed out',
        child: _SavedEventsRouteFrame(
          uid: null,
          savedEvents: const AsyncData<List<Event>>([]),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'saved list',
        child: _SavedEventsRouteFrame(
          savedEvents: AsyncData<List<Event>>(savedEvents),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'loading',
        child: const _SavedEventsRouteFrame(
          savedEvents: AsyncLoading<List<Event>>(),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'stream error',
        child: _SavedEventsRouteFrame(
          savedEvents: AsyncError<List<Event>>(
            StateError('Saved events failed'),
            StackTrace.empty,
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'empty saved events',
        child: const _SavedEventsRouteFrame(
          savedEvents: AsyncData<List<Event>>([]),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'past only',
        child: _SavedEventsRouteFrame(
          savedEvents: AsyncData<List<Event>>(pastOnlyEvents),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'text scale 2',
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(2)),
          child: _SavedEventsRouteFrame(
            savedEvents: AsyncData<List<Event>>(savedEvents),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'dark theme',
        child: Theme(
          data: AppTheme.dark,
          child: _SavedEventsRouteFrame(
            savedEvents: AsyncData<List<Event>>(savedEvents),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Body states',
  type: SavedEventsBody,
  path: '[Events]/Sections',
)
Widget savedEventsBodyStates(BuildContext context) {
  final events = widgetbookEventsAgendaEvents();
  SavedEventsListState state(List<Event> saves) => SavedEventsListState.from(
    guestEventCardsOf(saves),
    now: widgetbookEventsNow,
  );
  Widget body(SavedEventsListState? saves) => WidgetbookEventDeviceFrame(
    child: CatchRoot(
      child: CatchScreen(
        body: SavedEventsBody(
          data: saves == null
              ? const CatchData.loading()
              : CatchData.ready(saves),
          onOpenEvent: (_) {},
          onFindEvents: () {},
        ),
      ),
    ),
  );
  return WidgetbookScrollCatalogFrame(
    title: 'SavedEventsBody',
    catalogId: 'section.events.saved_body',
    children: [
      WidgetbookPageStateCard(
        label: 'next and later',
        child: body(state(events)),
      ),
      WidgetbookPageStateCard(
        label: 'gone by',
        child: body(state([widgetbookEventsPastEvent])),
      ),
      WidgetbookPageStateCard(label: 'loading', child: body(null)),
      WidgetbookPageStateCard(label: 'empty', child: body(state(const []))),
    ],
  );
}

class _SavedEventsRouteFrame extends StatelessWidget {
  const _SavedEventsRouteFrame({
    this.uid = widgetbookEventsViewerUid,
    this.savedEvents,
  });

  final String? uid;
  final AsyncValue<List<Event>>? savedEvents;

  @override
  Widget build(BuildContext context) {
    final effectiveSavedEvents =
        savedEvents ?? AsyncData<List<Event>>(widgetbookEventsAgendaEvents());
    return WidgetbookEventDeviceFrame(
      child: WidgetbookFixtureScope(
        overrides: [
          uidProvider.overrideWithValue(AsyncData<String?>(uid)),
          if (uid != null)
            watchSavedEventCardsProvider(
              uid!,
            ).overrideWithValue(_cardsAsync(effectiveSavedEvents)),
        ],
        child: SavedEventsScreen(referenceNow: widgetbookEventsNow),
      ),
    );
  }
}

/// The guest event cards a fixture's events would carry.
AsyncValue<List<GuestEventCard>> _cardsAsync(AsyncValue<List<Event>> events) =>
    switch (events) {
      AsyncData(:final value) => AsyncData(guestEventCardsOf(value)),
      AsyncError(:final error, :final stackTrace) => AsyncError(
        error,
        stackTrace,
      ),
      _ => const AsyncLoading(),
    };
