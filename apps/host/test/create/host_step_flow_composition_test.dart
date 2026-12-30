import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/create/edit_event_route_screen.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('create route loading uses the system screen', (tester) async {
    await _pump(
      tester,
      const CreateRouteScreen(organizerId: 'club-1'),
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        watchOrganizerProvider.overrideWith((ref, id) => const Stream.empty()),
      ],
    );

    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.byType(CatchLoadingIndicator), findsNothing);
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.text('New event'), findsOneWidget);
  });

  testWidgets('edit route loading uses the system screen', (tester) async {
    await _pump(
      tester,
      const EditEventRouteScreen(organizerId: 'club-1', eventId: 'event-1'),
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        watchOrganizerProvider.overrideWith((ref, id) => const Stream.empty()),
        watchEventProvider.overrideWith((ref, id) => const Stream.empty()),
      ],
    );

    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.byType(CatchLoadingIndicator), findsNothing);
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.text('Edit event'), findsOneWidget);
  });

  testWidgets('an event that is gone, not yours or unread each say so', (
    tester,
  ) async {
    var eventReads = 0;
    Future<void> show({
      required String uid,
      required Stream<Event?> Function() event,
    }) => _pump(
      tester,
      EditEventRouteScreen(
        key: UniqueKey(),
        organizerId: 'club-1',
        eventId: 'event-1',
      ),
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value(uid)),
        watchOrganizerProvider.overrideWith(
          (ref, id) => Stream.value(buildOrganizer()),
        ),
        watchEventProvider.overrideWith((ref, id) => event()),
      ],
    );

    await show(uid: 'host-1', event: () => Stream.value(null));
    await pumpUntilFound(tester, find.text('This event isn’t here anymore'));
    expect(find.text('Back to events'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await show(uid: 'someone-else', event: () => Stream.value(buildEvent()));
    await pumpUntilFound(
      tester,
      find.text('Only its hosts can edit this event'),
    );

    await tester.pumpWidget(const SizedBox());
    await show(
      uid: 'host-1',
      event: () => eventReads++ == 0
          ? Stream.error(StateError('refused'))
          : Stream.value(null),
    );
    await pumpUntilFound(tester, find.text('We couldn’t load this event'));
    expect(find.text('This event isn’t here anymore'), findsNothing);
    await tester.tap(find.text('Try again'));
    await pumpUntilFound(tester, find.text('This event isn’t here anymore'));
    expect(eventReads, 2);
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required List<Override> overrides,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    ),
  );
}
