import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/event_route_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The event route's own states, redrawn on the system: loading, an event
/// that is gone, and an event this host does not run.
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required Stream<String?> uid,
    required Stream<Organizer?> organizer,
    required Stream<Event?> event,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => uid),
          watchOrganizerProvider('club-1').overrideWith((ref) => organizer),
          watchEventProvider('event-1').overrideWith((ref) => event),
        ],
        child: MaterialApp(
          theme: CatchTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HostEventManageRouteScreen(
            organizerId: 'club-1',
            eventId: 'event-1',
            initialSection: HostEventManageSection.report,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('loading keeps the system screen and its title', (tester) async {
    final never = StreamController<Event?>();
    addTearDown(never.close);
    await pump(
      tester,
      uid: Stream.value('host-1'),
      organizer: Stream.value(buildOrganizer(ownerUserId: 'host-1')),
      event: never.stream,
    );
    expect(find.byType(CatchScreen), findsOneWidget);
    expect(find.byType(CatchLoadingIndicator), findsNothing);
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.text('Manage event'), findsOneWidget);
  });

  testWidgets('a read that failed says so and reads again', (tester) async {
    var reads = 0;
    await pump(
      tester,
      uid: Stream.value('host-1'),
      organizer: Stream.value(buildOrganizer(ownerUserId: 'host-1')),
      event: Stream<Event?>.multi((listener) {
        reads++;
        listener.addError(StateError('refused'));
      }),
    );
    await pumpUntilFound(tester, find.byType(CatchErrorState));
    expect(find.text('We couldn’t load this event'), findsOneWidget);
    expect(find.text('This event isn’t here anymore'), findsNothing);
    final before = reads;
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(reads, greaterThan(before));
  });

  testWidgets('an event that is gone says so with a way back', (tester) async {
    await pump(
      tester,
      uid: Stream.value('host-1'),
      organizer: Stream.value(buildOrganizer(ownerUserId: 'host-1')),
      event: Stream.value(null),
    );
    await tester.pump();
    expect(find.text('This event isn’t here anymore'), findsOneWidget);
    expect(find.text('Back to events'), findsOneWidget);
    expect(find.byType(CatchTopBar), findsOneWidget);
  });

  testWidgets('a host who does not run the organizer cannot manage it', (
    tester,
  ) async {
    await pump(
      tester,
      uid: Stream.value('someone-else'),
      organizer: Stream.value(buildOrganizer(ownerUserId: 'host-1')),
      event: Stream.value(buildEvent()),
    );
    await tester.pump();
    expect(find.text('Only its hosts can open this event'), findsOneWidget);
    expect(find.byIcon(CatchIcons.locked), findsOneWidget);
    expect(find.byType(CatchTopBar), findsOneWidget);
  });
}
