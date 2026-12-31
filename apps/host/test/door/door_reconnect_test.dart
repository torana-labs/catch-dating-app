import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/door/door_screen.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../ui_captures/shared/door_capture.dart';

/// Counts how often the saved check-ins are sent.
final class _Roster extends HostOperationalRosterController {
  _Roster(super.ref);

  int sent = 0;

  @override
  Future<HostAttendanceOutboxSummary> loadAttendanceOutbox(
    String eventId,
  ) async => const HostAttendanceOutboxSummary([]);

  @override
  Future<HostAttendanceOutboxSummary> flushAttendanceOutbox(
    String eventId,
  ) async {
    sent++;
    return const HostAttendanceOutboxSummary([]);
  }
}

void main() {
  testWidgets('check-ins saved offline are sent when the phone is back online, '
      'and not before', (tester) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final network = StreamController<List<ConnectivityResult>>.broadcast();
    addTearDown(network.close);
    late _Roster roster;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWithValue(const AsyncData<String?>('host-1')),
          appConnectivityProvider.overrideWith((ref) => network.stream),
          hostOperationalRosterControllerProvider.overrideWith(
            (ref) => roster = _Roster(ref),
          ),
          watchEventAttendeesProvider(
            doorEvent.id,
          ).overrideWith((ref) => Stream.value(doorAttendees)),
          watchEventParticipationsForEventProvider(
            doorEvent.id,
          ).overrideWith((ref) => Stream.value(doorParticipations)),
          hostEventRosterInsightsProvider(
            doorEvent.id,
          ).overrideWith((ref) => Stream.value(doorLabels)),
          watchEventProvider(
            doorEvent.id,
          ).overrideWith((ref) => Stream.value(doorEvent)),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light,
          home: DoorScreen(eventId: doorEvent.id, initialEvent: doorEvent),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    network.add(const [ConnectivityResult.none]);
    await pumpFeatureUi(tester);
    expect(roster.sent, 0);

    network.add(const [ConnectivityResult.wifi]);
    await pumpFeatureUi(tester);
    expect(roster.sent, 1);
  });
}
