import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/events/event_workspace_body.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/event_workspace_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/events_fixtures.dart';

/// Who may open an event: it stays shut until both the account and the
/// organizer have been read and say this person hosts it.
void main() {
  final organizer = HostOperationsFixtures.primaryOrganizer;
  final host = organizer.hostUserId!;
  final open = find.byType(HostEventWorkspaceBody);
  final live = find.byKey(const ValueKey<String>('host-event-open-live'));
  final failed = find.text('We couldn’t load this event');

  Future<void> pump(
    WidgetTester tester, {
    required Stream<String?> Function() uid,
    required Stream<Organizer?> Function() read,
  }) async {
    tester.view.physicalSize = const Size(393, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final request = HostEventRequest(
      organizerId: organizer.id,
      eventId: tonightEvent.id,
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          uidProvider.overrideWith((ref) => uid()),
          watchOrganizerProvider(organizer.id).overrideWith((ref) => read()),
          hostEventWorkspaceControllerProvider(
            request,
          ).overrideWithValue(workspaceReady()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HostEventWorkspaceScreen(
            organizerId: organizer.id,
            eventId: tonightEvent.id,
            now: eventsNow,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('an organizer that could not be read never opens the event', (
    tester,
  ) async {
    var reads = 0;
    await pump(
      tester,
      uid: () => Stream.value('someone-else'),
      read: () => reads++ == 0
          ? Stream.error(StateError('refused'))
          : Stream.value(organizer),
    );
    expect(failed, findsOneWidget);
    expect(open, findsNothing);
    expect(live, findsNothing);
    expect(find.text('Tuesday Trivia Night'), findsNothing);

    // The second read answers, and the answer is still no.
    await tester.tap(find.text('Try again'));
    await pumpUntilFound(
      tester,
      find.text('Only its hosts can open this event'),
    );
    expect(open, findsNothing);
    expect(live, findsNothing);
  });

  testWidgets('an account that could not be read never opens the event', (
    tester,
  ) async {
    var reads = 0;
    await pump(
      tester,
      uid: () => reads++ == 0
          ? Stream.error(StateError('refused'))
          : Stream.value(host),
      read: () => Stream.value(organizer),
    );
    expect(failed, findsOneWidget);
    expect(open, findsNothing);

    await tester.tap(find.text('Try again'));
    await pumpUntilFound(tester, open);
    expect(live, findsOneWidget);
  });

  testWidgets('while access is read the event is an outline', (tester) async {
    await pump(
      tester,
      uid: () => Stream.value(host),
      read: () => const Stream.empty(),
    );
    expect(open, findsNothing);
    expect(live, findsNothing);
    expect(find.byType(CatchSkeleton), findsWidgets);
    expect(find.text('Only its hosts can open this event'), findsNothing);
  });

  testWidgets('a host opens it', (tester) async {
    await pump(
      tester,
      uid: () => Stream.value(host),
      read: () => Stream.value(organizer),
    );
    await pumpUntilFound(tester, open);
    expect(failed, findsNothing);
  });
}
