import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_definition.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/sends/campaign_screen.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const organizerId = 'organizer-1';
  final organizer = buildOrganizer(id: organizerId);
  final audience = _audience(organizerId);

  Future<void> pump(
    WidgetTester tester, {
    AsyncValue<HostSavedAudienceSummaryPage>? groups,
    Stream<List<Event>> Function()? events,
    List<String> variables = const [],
  }) async {
    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          hostAllSavedAudienceSummariesProvider(organizerId).overrideWithValue(
            groups ??
                AsyncData(
                  HostSavedAudienceSummaryPage(
                    audiences: [_summaryOf(audience)],
                    nextCursor: null,
                  ),
                ),
          ),
          hostMessagingSetupProvider(
            organizerId,
          ).overrideWithValue(AsyncData(_setup(organizerId, variables))),
          watchEventsForOrganizerProvider(organizerId).overrideWith(
            (ref) => events?.call() ?? Stream.value(const <Event>[]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: HostCampaignScreen(
                organizer: organizer,
                initialSavedAudienceId: audience.audienceId,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('initial audience id selects the Customers-owned audience', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Lapsed customers · 12 people at last preview'), findsOne);
  });

  testWidgets('no groups offers a new one; a failed read of them does not', (
    tester,
  ) async {
    await pump(
      tester,
      groups: const AsyncData(
        HostSavedAudienceSummaryPage(audiences: [], nextCursor: null),
      ),
    );
    expect(find.text('No groups yet'), findsOne);
    expect(find.text('New group'), findsOne);

    await tester.pumpWidget(const SizedBox.shrink());
    await pump(
      tester,
      groups: AsyncError(StateError('offline'), StackTrace.empty),
    );
    expect(find.text('No groups yet'), findsNothing);
    expect(find.text('We couldn’t load your groups'), findsOne);
    expect(find.text('Try again'), findsOne);
  });

  testWidgets('events that could not be read say so and are read again, '
      'never an empty list', (tester) async {
    var reads = 0;
    await pump(
      tester,
      variables: const ['invite_url'],
      events: () => ++reads == 1
          ? Stream.error(StateError('offline'))
          : Stream.value([buildEvent(id: 'supper', organizerId: organizerId)]),
    );
    expect(find.text('We couldn’t load your events'), findsOne);
    expect(find.text('Choose an event'), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();
    expect(reads, 2);
    expect(find.text('We couldn’t load your events'), findsNothing);
    expect(find.text('Choose an event'), findsOne);
  });
}

HostMessagingSetup _setup(String organizerId, List<String> variables) =>
    HostMessagingSetup(
      organizerId: organizerId,
      providerConfigured: true,
      embeddedSignup: const HostWhatsappEmbeddedSignupConfig(
        appId: 'app-id',
        configId: 'config-id',
        graphVersion: 'v24.0',
      ),
      connection: const HostWhatsappConnection(
        connectionId: 'connection-1',
        status: 'active',
        displayPhoneNumber: '+91 98765 43210',
        verifiedName: 'Catch Social',
        qualityRating: 'GREEN',
        messagingLimitTier: 'TIER_1K',
        templateSyncStatus: 'ready',
        webhookStatus: 'healthy',
        testStatus: 'verified',
        revision: 1,
      ),
      templates: [
        HostWhatsappTemplate(
          templateId: 'template-1',
          name: 'organizer_update',
          language: 'en_US',
          category: 'MARKETING',
          status: 'APPROVED',
          variableNames: variables,
          hasMediaHeader: false,
          buttonKinds: const [],
        ),
      ],
    );

HostSavedAudienceSummary _summaryOf(HostSavedAudience audience) =>
    HostSavedAudienceSummary(
      organizerId: audience.organizerId,
      audienceId: audience.audienceId,
      name: audience.name,
      status: audience.status,
      isStatic: audience.definition.isStatic,
      revision: audience.revision,
      lastPreviewMatchCount: audience.lastPreviewMatchCount,
      lastPreviewAt: audience.lastPreviewAt,
      updatedAt: audience.updatedAt,
    );

HostSavedAudience _audience(String organizerId) => HostSavedAudience(
  organizerId: organizerId,
  audienceId: 'audience-1',
  name: 'Lapsed customers',
  status: 'active',
  definition: const HostSavedAudienceDefinition(
    join: HostSavedAudienceJoin.all,
    predicates: [
      HostSavedAudienceComputedSegment(HostAudienceSegment.lapsedRegular),
    ],
  ),
  definitionHash:
      'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
  definitionVersion: 1,
  revision: 1,
  lastPreviewMatchCount: 12,
  lastPreviewAt: DateTime(2026, 8, 30),
  createdAt: DateTime(2026, 8, 30),
  updatedAt: DateTime(2026, 8, 30),
);
