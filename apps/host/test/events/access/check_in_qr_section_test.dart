import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_venue_session.dart';
import 'package:catch_host_app/events/access/check_in_qr_section.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Host QR carries a live session while share remains static', (
    tester,
  ) async {
    const runtimeId = 'runtime_123456789012345678901234';
    const token =
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
    final event = buildEvent().copyWith(
      runtimeAccess: const EventRuntimeAccess(
        enabled: true,
        publicRuntimeId: runtimeId,
        walkInPolicy: EventRuntimeWalkInPolicy.deny,
        termsVersion: 'event-runtime-v1',
      ),
    );
    await pumpEventsTestApp(
      tester,
      HostEventCheckInQrSheet(event: event),
      overrides: [
        _clock(event.startTime),
        eventVenueSessionProvider(event.id).overrideWith(
          (ref) => Stream.value(
            const EventVenueSession(
              eventId: 'event-1',
              venueSessionToken: token,
              expiresAtMillis: 2000,
              refreshAfterMillis: 1000,
            ),
          ),
        ),
      ],
      signedInUid: 'host-1',
    );
    await tester.pump();

    final qrData = hostEventVenueQrData(event: event, venueSessionToken: token);
    expect(qrData, contains('#eventId=event-1&venueSession='));
    expect(qrData, contains(token));
    expect(qrData, isNot(event.runtimeJoinUri().toString()));
    expect(
      find.byKey(const ValueKey('host_event_live_qr_2000')),
      findsOneWidget,
    );
    expect(
      tester.widget<CatchQrImage>(find.byType(CatchQrImage)).value,
      qrData,
    );
    expect(find.text('Share the guest link'), findsOneWidget);
  });

  testWidgets('before check-in opens it says when, and asks for no code', (
    tester,
  ) async {
    final event = buildEvent().copyWith(
      runtimeAccess: const EventRuntimeAccess(
        enabled: true,
        publicRuntimeId: 'runtime_123456789012345678901234',
        walkInPolicy: EventRuntimeWalkInPolicy.deny,
        termsVersion: 'event-runtime-v1',
      ),
    );
    var asked = false;
    var now = event.startTime.subtract(const Duration(minutes: 30));
    await pumpEventsTestApp(
      tester,
      HostEventCheckInQrSheet(event: event),
      overrides: [
        appClockProvider.overrideWithValue(AppClock.custom(() => now)),
        eventVenueSessionProvider(event.id).overrideWith((ref) {
          asked = true;
          return const Stream.empty();
        }),
      ],
      signedInUid: 'host-1',
    );
    await tester.pump();
    expect(find.textContaining('The code shows here from'), findsOneWidget);
    expect(find.text('Share the guest link'), findsOneWidget);
    expect(asked, isFalse);

    // A sheet held open shows the code once it can.
    now = event.startTime.subtract(const Duration(minutes: 9));
    await pumpFeatureUiFor(tester, const Duration(seconds: 61));
    expect(asked, isTrue);
  });
}

Override _clock(DateTime now) =>
    appClockProvider.overrideWithValue(AppClock.custom(() => now));
