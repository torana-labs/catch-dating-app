import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_audience/domain/crm/host_campaign.dart';
import 'package:catch_audience/domain/crm/host_campaign_policy.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_audience/domain/crm/host_saved_audience.dart';
import 'package:catch_audience/domain/crm/host_saved_audience_definition.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_forms/domain/forms/host_form_configuration.dart';
import 'package:catch_forms/domain/forms/host_form_summary.dart';
import 'package:catch_host_app/forms/host_forms_controller.dart';
import 'package:catch_host_app/people/sends/campaign_screen.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/forms/forms_fixtures.dart';

const _organizerId = 'organizer-1';

HostWhatsappTemplate _template(List<String> variableNames) =>
    HostWhatsappTemplate(
      templateId: 'template-1',
      name: 'organizer_update',
      language: 'en_US',
      category: 'MARKETING',
      status: 'APPROVED',
      variableNames: variableNames,
      hasMediaHeader: false,
      buttonKinds: const [],
    );

/// The composer for one approved template, with [forms] published.
Future<_Campaigns> _pumpComposer(
  WidgetTester tester, {
  List<String> variableNames = const [],
  List<HostFormSummary> forms = const [],
}) async {
  final audience = _audience(_organizerId);
  final campaigns = _Campaigns();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        hostCampaignRepositoryProvider.overrideWithValue(campaigns),
        hostFormsDirectoryPagesProvider.overrideWithBuild((ref, notifier) {
          expect(notifier.request.statuses, {
            HostFormLifecycleStatus.published,
          });
          return Stream.value(LivePages(items: forms, hasMore: false));
        }),
        hostAllSavedAudienceSummariesProvider(_organizerId).overrideWithValue(
          AsyncData(
            HostSavedAudienceSummaryPage(
              audiences: [_summaryOf(audience)],
              nextCursor: null,
            ),
          ),
        ),
        hostMessagingSetupProvider(_organizerId).overrideWithValue(
          AsyncData(
            HostMessagingSetup(
              organizerId: _organizerId,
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
                verifiedName: 'Lantern Lane',
                qualityRating: 'GREEN',
                messagingLimitTier: 'TIER_1K',
                templateSyncStatus: 'ready',
                webhookStatus: 'healthy',
                testStatus: 'verified',
                revision: 1,
              ),
              templates: [_template(variableNames)],
            ),
          ),
        ),
        watchEventsForOrganizerProvider(
          _organizerId,
        ).overrideWith((ref) => Stream.value(const <Event>[])),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: HostCampaignScreen(
              organizer: buildOrganizer(id: _organizerId),
              initialSavedAudienceId: audience.audienceId,
            ),
          ),
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return campaigns;
}

/// Keeps the draft the composer saves.
class _Campaigns extends Fake implements HostCampaignRepository {
  HostCampaignDraft? saved;

  @override
  Future<HostCampaign> upsertCampaign(
    String organizerId,
    HostCampaignDraft draft,
  ) async {
    saved = draft;
    return _preview;
  }

  @override
  Future<HostCampaign> previewCampaign(
    String organizerId,
    HostCampaign campaign,
  ) async => campaign;
}

const _preview = HostCampaign(
  organizerId: _organizerId,
  campaignId: 'campaign-1',
  status: 'previewed',
  revision: 1,
  audienceCounts: HostCampaignCounts({}),
  deliveryCounts: HostCampaignCounts({}),
  senderStatus: 'active',
  templateStatus: 'APPROVED',
  canApprove: false,
  canDispatch: false,
  blockers: {HostCampaignBlockers.formUnavailable},
);

void main() {
  testWidgets('initial audience id selects the Customers-owned audience', (
    tester,
  ) async {
    await _pumpComposer(tester);

    expect(find.text('Lapsed customers · 12 people at last preview'), findsOne);
    expect(find.byKey(const ValueKey('host-campaign-form')), findsNothing);
  });

  testWidgets('a template with a form link sends the form the host picked', (
    tester,
  ) async {
    final campaigns = await _pumpComposer(
      tester,
      variableNames: const ['form_url'],
      forms: [formSummary(formId: 'join', title: 'Join the Sunday run')],
    );
    // The server fills the link in, so the host is never asked to type it.
    expect(find.text('form_url'), findsNothing);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('host-campaign-name')),
        matching: find.byType(EditableText),
      ),
      'Tell us',
    );
    final preview = find.byKey(const ValueKey('host-campaign-preview'));
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await pumpFeatureUi(tester);
    expect(campaigns.saved, isNull, reason: 'a form must be picked first');

    final field = tester.widget<CatchField<HostFormSummary>>(
      find.byKey(const ValueKey('host-campaign-form')),
    );
    expect(field.values, hasLength(1));
    field.onChanged!(field.values!.single);
    await pumpFeatureUi(tester);
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await pumpFeatureUi(tester);

    expect(campaigns.saved!.formId, 'join');
    expect(campaigns.saved!.eventId, isNull);
    expect(campaigns.saved!.templateVariables, isEmpty);
    expect(find.textContaining('This form isn’t taking answers now'), findsOne);
  });

  testWidgets('with no published form the composer says what to do', (
    tester,
  ) async {
    await _pumpComposer(tester, variableNames: const ['form_token']);

    expect(find.byKey(const ValueKey('host-campaign-no-form')), findsOne);
  });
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
