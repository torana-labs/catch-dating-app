import 'dart:async';

import 'package:catch_audience/data/host_provider_repository.dart';
import 'package:catch_host_app/events/access/event_share_body.dart';
import 'package:catch_host_app/events/access/host_event_staff_section.dart';
import 'package:catch_host_app/events/event_close_out_body.dart';
import 'package:catch_host_app/events/event_close_out_state.dart';
import 'package:catch_host_app/events/roster/host_luma_connection_sheet.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/events_fixtures.dart';
import '../support/organizer/organizer_fixtures.dart';

class _Staff extends Fake implements HostEventStaffRepository {
  _Staff(this.list);

  Future<HostEventStaffList> Function() list;

  @override
  Future<HostEventStaffList> listStaff({
    required String organizerId,
    required String eventId,
  }) => list();
}

class _Calendar extends Fake implements HostOperationalRosterController {
  _Calendar(this.answer);

  Future<HostProviderEventChoices> Function() answer;

  @override
  Future<HostProviderEventChoices> listLumaEvents({
    required String organizerId,
    required String eventId,
    required String apiKey,
  }) => answer();
}

/// Parts of an event's pages: an answer of nothing, one still on its way and
/// one that failed each read differently.
void main() {
  Future<void> pump(WidgetTester tester, Widget child, {_Staff? staff}) =>
      tester.pumpWidget(
        ProviderScope(
          overrides: [
            if (staff != null)
              hostEventStaffRepositoryProvider.overrideWithValue(staff),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: CatchRoot(
              child: CatchScreen(body: CatchPageBody.screen(child: child)),
            ),
          ),
        ),
      );

  testWidgets('Share: no invite links, and links still being read', (
    tester,
  ) async {
    Widget share({bool read = true}) => HostEventShareBody(
      link: 'joinoutmore.com/e/night',
      inviteOnly: true,
      inviteLinks: read ? const [] : null,
      onCopy: () {},
      onShare: () {},
    );
    await pumpOrganizerBody(tester, share());
    expect(find.text('No invite links yet'), findsOneWidget);

    await pumpOrganizerBody(tester, share(read: false));
    expect(find.text('No invite links yet'), findsNothing);
    expect(find.byType(CatchSkeleton), findsWidgets);
  });

  testWidgets('Close-out: with no bookings nobody is said to have come', (
    tester,
  ) async {
    await pumpOrganizerBody(
      tester,
      HostEventCloseOutBody(
        state: const HostEventCloseOutState(
          status: HostEventCloseOutStatus.ready,
        ),
        marks: const {},
        onMark: (_, _) {},
        onRetry: () {},
      ),
    );
    expect(find.text('Everyone who booked came'), findsNothing);
    expect(find.text('Nobody has booked yet'), findsOneWidget);
  });

  testWidgets('Close-out: all in, and a report still being read', (
    tester,
  ) async {
    await pumpOrganizerBody(
      tester,
      HostEventCloseOutBody(
        state: const HostEventCloseOutState(
          status: HostEventCloseOutStatus.ready,
          came: 28,
          booked: 28,
          reportLoading: true,
        ),
        marks: const {},
        onMark: (_, _) {},
        onRetry: () {},
      ),
    );
    expect(find.text('Everyone who booked came'), findsOneWidget);
    expect(find.text('Attendance report'), findsOneWidget);
    expect(find.byType(CatchSkeleton), findsWidgets);
  });

  testWidgets('Helpers: loading, failed with a retry, then none', (
    tester,
  ) async {
    final first = Completer<HostEventStaffList>();
    final staff = _Staff(() => first.future);
    await pump(
      tester,
      HostEventStaffSection(
        organizerId: eventsOrganizerId,
        eventId: tonightEvent.id,
      ),
      staff: staff,
    );
    await tester.tap(find.text('Event staff access'));
    await tester.pump();
    await tester.pump();
    expect(find.text('No helpers yet'), findsNothing);
    expect(find.byType(CatchSkeleton), findsWidgets);

    first.completeError(const NetworkException('offline', 'No connection.'));
    await pumpUntilFound(tester, find.text('We couldn’t load your helpers'));
    expect(find.text('No helpers yet'), findsNothing);

    await pumpFeatureUi(tester);
    staff.list = () async =>
        HostEventStaffList(eventId: tonightEvent.id, members: const []);
    await tester.tap(find.text('Try again'));
    await pumpUntilFound(tester, find.text('No helpers yet'));
  });

  testWidgets('Calendar import: a failure says so in place and tries again; '
      'a key with nothing to manage offers another', (tester) async {
    final calendar = _Calendar(
      () async => throw const NetworkException('offline', 'No connection.'),
    );
    await pump(
      tester,
      HostLumaConnectionSheet(
        organizerId: eventsOrganizerId,
        eventId: tonightEvent.id,
        controller: calendar,
      ),
    );
    await tester.enterText(find.byType(EditableText), 'a-long-enough-key-1');
    await tester.pump();
    await tester.tap(find.text('Check key and choose event'));
    await pumpUntilFound(tester, find.text('Try again'));

    calendar.answer = () async => const HostProviderEventChoices(
      calendarName: 'Harbor nights',
      events: [],
      truncated: false,
    );
    await tester.tap(find.text('Try again'));
    await pumpUntilFound(tester, find.text('This key has no events to manage'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Change key'));
    await pumpFeatureUi(tester);
    // Back at the key, with nothing chosen.
    expect(find.text('This key has no events to manage'), findsNothing);
    expect(find.byType(EditableText), findsOneWidget);
  });
}
