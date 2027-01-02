import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/events/event_guests_controller.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/event_workspace_screen.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
import 'package:catch_insights/data/event_report_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../support/events/events_fixtures.dart';

// The server makes the guest list. A host who leaves the screen while it does
// still gets the file, and a failure then throws nothing at a closed screen.

void main() {
  setUpAll(loadCatchTestFonts);

  for (final fails in [false, true]) {
    testWidgets('a guest-list download that ${fails ? 'fails' : 'arrives'} '
        'after the screen closes is safe', (tester) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final organizer = HostOperationsFixtures.primaryOrganizer;
      final uid = organizer.hostUserId!;
      final request = HostEventRequest(
        organizerId: organizer.id,
        eventId: tonightEvent.id,
      );
      final reports = _SlowReports();
      final shared = <ShareParams>[];
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value(uid)),
          hostOperableOrganizersProvider(
            uid,
          ).overrideWithValue(AsyncData([organizer])),
          watchOrganizerProvider(
            organizer.id,
          ).overrideWith((ref) => Stream.value(organizer)),
          hostEventWorkspaceControllerProvider(
            request,
          ).overrideWithValue(workspaceReady()),
          hostEventGuestsControllerProvider(
            request,
          ).overrideWithValue(guestsReady()),
          eventReportRepositoryProvider.overrideWithValue(reports),
          externalShareControllerProvider.overrideWithValue(
            ExternalShareController((params) async => shared.add(params)),
          ),
          errorLoggerProvider.overrideWithValue(ErrorLogger.silent()),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HostEventWorkspaceScreen(
              organizerId: organizer.id,
              eventId: tonightEvent.id,
              view: HostEventView.guests,
              now: eventsNow,
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);

      await tester.tap(findByTooltip('Event actions'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Download the guest list'));
      await pumpFeatureUi(tester);
      expect(reports.asked, [EventReport.guests]);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SizedBox(),
        ),
      );
      if (fails) {
        reports.answer.completeError(StateError('offline'));
      } else {
        reports.answer.complete((fileName: 'guests.csv', csv: 'Guest'));
      }
      await pumpFeatureUi(tester);

      expect(tester.takeException(), isNull);
      expect(shared, hasLength(fails ? 0 : 1));
      await pumpFeatureUiFor(tester, const Duration(minutes: 1));
    });
  }
}

final class _SlowReports extends Fake implements EventReportRepository {
  final answer = Completer<EventReportFile>();
  final asked = <EventReport>[];

  @override
  Future<EventReportFile> export({
    required String organizerId,
    required String eventId,
    required EventReport report,
  }) {
    asked.add(report);
    return answer.future;
  }
}
