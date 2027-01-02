import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_definition.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/sends/campaign_screen.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/kept_drafts.dart';

void main() {
  testWidgets('initial audience id selects the Customers-owned audience', (
    tester,
  ) async {
    await _pumpCampaign(tester);
    expect(find.text('Lapsed customers'), findsOne);
    expect(find.text('12 people at the last count'), findsOne);
  });

  testWidgets('a campaign with something missing says so over the button, and '
      'one that failed keeps what was typed', (tester) async {
    final campaigns = _Campaigns();
    await _pumpCampaign(tester, campaigns: campaigns);
    final preview = find.byKey(const ValueKey('host-campaign-preview'));
    await tester.ensureVisible(preview);
    await pumpFeatureUi(tester);
    await tester.tap(preview);
    await pumpFeatureUi(tester);
    expect(campaigns.saved, isEmpty);
    expect(find.textContaining('Give it a name'), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-campaign-name')),
        matching: find.byType(EditableText),
      ),
      'Spring evenings',
    );
    await tester.pump();
    expect(find.textContaining('Give it a name'), findsNothing);
    await tester.ensureVisible(preview);
    await pumpFeatureUi(tester);
    await tester.tap(preview);
    await pumpFeatureUi(tester);
    await pumpFeatureUiFor(tester, const Duration(minutes: 1));
    expect(campaigns.saved, ['Spring evenings']);
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(find.text('Spring evenings'), findsOneWidget);
  });

  testWidgets('a campaign goes out once approved, or on a day and a time', (
    tester,
  ) async {
    final campaigns = _Campaigns();
    await _pumpCampaign(tester, campaigns: campaigns);
    final time = find.byKey(const ValueKey('host-campaign-time'));
    expect(time, findsNothing);

    final day = DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 9));
    void pick<W extends Widget>(void Function(W field) change) =>
        change(tester.widget<W>(find.byType(W)));
    pick<CatchDateField>((field) => field.onChanged!(day));
    await tester.pump();
    pick<CatchTimeField>(
      (field) => field.onChanged!(const TimeOfDay(hour: 18, minute: 30)),
    );
    await tester.pump();
    // Another day keeps the time.
    final later = day.add(const Duration(days: 1));
    pick<CatchDateField>((field) => field.onChanged!(later));
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-campaign-name')),
        matching: find.byType(EditableText),
      ),
      'Spring evenings',
    );
    await tester.pump();
    final preview = find.byKey(const ValueKey('host-campaign-preview'));
    await tester.ensureVisible(preview);
    await pumpFeatureUi(tester);
    await tester.tap(preview);
    await pumpFeatureUiFor(tester, const Duration(minutes: 1));
    expect(
      campaigns.scheduled,
      DateTime(later.year, later.month, later.day, 18, 30),
    );

    pick<CatchDateField>((field) => field.onChanged!(null));
    await tester.pump();
    expect(time, findsNothing);
  });

  testWidgets('what was typed comes back until the campaign is saved', (
    tester,
  ) async {
    final phone = MemoryCommandJournalStorage();
    final fields = find.byType(EditableText);
    List<String> typed() => [
      for (final field in tester.widgetList<EditableText>(fields))
        field.controller.text,
    ];
    await _pumpCampaign(tester, variables: ['theme'], phone: phone);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-campaign-name')),
        matching: fields,
      ),
      'Spring evenings',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-campaign-blank-theme')),
        matching: fields,
      ),
      'Board games',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpFeatureUi(tester);

    await _pumpCampaign(tester, variables: ['theme'], phone: phone);
    expect(typed(), containsAll(['Spring evenings', 'Board games']));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

/// Refuses every campaign, and keeps the names it was given.
class _Campaigns extends Fake implements HostAudienceController {
  final saved = <String>[];
  DateTime? scheduled;

  @override
  Future<HostCampaign> saveAndPreviewCampaign({
    required String organizerId,
    required HostCampaignDraft draft,
  }) async {
    saved.add(draft.name);
    scheduled = draft.scheduledAt;
    throw StateError('offline');
  }
}

Future<void> _pumpCampaign(
  WidgetTester tester, {
  HostAudienceController? campaigns,
  List<String> variables = const [],
  MemoryCommandJournalStorage? phone,
}) async {
  const organizerId = 'organizer-1';
  final organizer = buildOrganizer(id: organizerId);
  final audience = _audience(organizerId);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        if (phone != null) ...keptDraftOverrides(phone),
        if (campaigns != null)
          hostAudienceControllerProvider.overrideWithValue(campaigns),
        hostAllSavedAudienceSummariesProvider(organizerId).overrideWithValue(
          AsyncData(
            HostSavedAudienceSummaryPage(
              audiences: [_summaryOf(audience)],
              nextCursor: null,
            ),
          ),
        ),
        hostMessagingSetupProvider(organizerId).overrideWithValue(
          AsyncData(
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
                  buttonKinds: [],
                ),
              ],
            ),
          ),
        ),
        watchEventsForOrganizerProvider(
          organizerId,
        ).overrideWith((ref) => Stream.value(const <Event>[])),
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
