import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_venue_session.dart';
import 'package:catch_host_app/events/access/check_in_qr_section.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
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
      HostEventCheckInQrSection(event: event),
      overrides: [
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
}
