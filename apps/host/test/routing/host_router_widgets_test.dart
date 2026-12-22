import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/create/create_screen.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/sends/sends_screen.dart';
import 'package:catch_host_app/routing/host_router.dart' as app_router;
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/persistence/command_journal_provider.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_helpers;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The Host router's own route behaviour; moves with host_router into
// apps/host (R2b, #2373).

void main() {
  test(
    'legacy Programs URL preserves organizer, saved ID and remaining query on Events',
    () {
      final original = Uri.parse(
        '/host/programs?organizerId=org-1&programId=program-1&tag=a&tag=b',
      );
      final redirected = Uri.parse(
        app_router.hostProgramsLegacyRedirect(original),
      );
      expect(redirected.path, '/host/events');
      expect(redirected.queryParametersAll, original.queryParametersAll);
    },
  );

  test('host inbox route restores the campaigns saved audience', () {
    final screen =
        app_router.hostMessagesScreenForUri(
              Uri.parse(
                '/host/inbox?workspace=campaigns&compose=1&audienceId=audience-1&eventId=event-1',
              ),
              initialOrganizerId: 'organizer-2',
            )
            as HostSendsScreen;

    expect(screen.initialSavedAudienceId, 'audience-1');
    expect(screen.initialOrganizerId, 'organizer-2');
    expect(screen.preferredEventId, 'event-1');
  });

  test('saved audience compose restores its organizer from the URI', () {
    final screen =
        app_router.hostMessagesScreenForUri(
              Uri.parse(
                '/host/inbox?workspace=campaigns&compose=1&audienceId=audience-1&organizerId=organizer-2',
              ),
            )
            as HostSendsScreen;
    expect(screen.initialOrganizerId, 'organizer-2');
    expect(screen.initialSavedAudienceId, 'audience-1');
  });

  test('host inbox route opens Sends on what to send, or on one campaign', () {
    final chooser =
        app_router.hostMessagesScreenForUri(
              Uri.parse('/host/inbox?workspace=campaigns&compose=choose'),
            )
            as HostSendsScreen;
    expect(chooser.startOnChooser, isTrue);
    expect(chooser.initialSavedAudienceId, isNull);
    final report =
        app_router.hostMessagesScreenForUri(
              Uri.parse('/host/inbox?workspace=campaigns&campaignId=c-1'),
            )
            as HostSendsScreen;
    expect(report.startOnChooser, isFalse);
    expect(report.initialCampaignId, 'c-1');
  });

  test('host inbox route ignores an audience outside compose mode', () {
    final screen = app_router.hostMessagesScreenForUri(
      Uri.parse('/host/inbox?workspace=campaigns&audienceId=audience-1'),
    );

    expect(screen, isA<HostSendsScreen>());
    expect((screen as HostSendsScreen).initialSavedAudienceId, isNull);
  });

  test('host inbox route parses program scope and organizer', () {
    expect(
      app_router.hostInboxScopeForQuery({
        'programId': 'program-1',
        'organizerId': 'organizer-2',
      }),
      const HostInboxScope.program('program-1'),
    );
  });

  test('host inbox route prefers event scope over program scope', () {
    expect(
      app_router.hostInboxScopeForQuery({
        'eventId': 'event-1',
        'programId': 'program-1',
      }),
      const HostInboxScope.event('event-1'),
    );
  });

  testWidgets(
    'create-event route fetches the club when no extra is available',
    (tester) async {
      final organizer = organizer_helpers.buildOrganizer();
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          watchOrganizerProvider(
            'club-1',
          ).overrideWith((ref) => Stream.value(organizer)),
          commandJournalStorageProvider.overrideWith((ref) {
            final storage = MemoryCommandJournalStorage();
            return () async => storage;
          }),
        ],
      );
      addTearDown(container.dispose);
      final uidSubscription = container.listen(
        uidProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(uidSubscription.close);
      await container.pump();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const CreateRouteScreen(organizerId: 'club-1'),
          ),
        ),
      );

      await tester.pump();
      await tester.pump();

      expect(find.byType(CreateScreen), findsOneWidget);
      expect(find.text('Club not found.'), findsNothing);
      // The create flow schedules draft timers; unmount to settle them.
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpFeatureUiFor(tester, const Duration(seconds: 5));
    },
  );
}
