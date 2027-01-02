import 'package:catch_audience/data/crm/host_saved_audience_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_messaging_setup.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/people/sends/sends_screen.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../support/people/people_captures.dart';
import '../../support/people/people_fixtures.dart';
import 'host_campaign_phone.dart';

/// The same campaign being written for a saved group, with an invite.
final hostCampaignFormCapture = ScreenCaptureEntry(
  id: 'host_campaign_form',
  routeIds: const <String>['hostInboxScreen'],
  device: CaptureDevice.claudePhone390,
  disableAnimations: true,
  providerOverrides: [
    ...hostPeopleCaptureOverrides(sends: hostCampaignSends),
    hostMessagingSetupProvider(peopleOrganizer.id).overrideWithValue(
      AsyncData(
        HostMessagingSetup(
          organizerId: peopleOrganizer.id,
          providerConfigured: true,
          embeddedSignup: const HostWhatsappEmbeddedSignupConfig(
            appId: 'app-id',
            configId: 'config-id',
            graphVersion: 'v24.0',
          ),
          connection: const HostWhatsappConnection(
            connectionId: 'connection-1',
            status: 'active',
            displayPhoneNumber: '+91 98200 00001',
            verifiedName: 'Lantern Lane',
            qualityRating: 'GREEN',
            messagingLimitTier: 'TIER_1K',
            templateSyncStatus: 'ready',
            webhookStatus: 'healthy',
            testStatus: 'verified',
            revision: 1,
          ),
          templates: const [
            HostWhatsappTemplate(
              templateId: 'next_event',
              name: 'next_event',
              language: 'en',
              category: 'MARKETING',
              status: 'APPROVED',
              variableNames: ['first_name', 'theme'],
              hasMediaHeader: false,
              buttonKinds: [],
            ),
          ],
        ),
      ),
    ),
    hostAllSavedAudienceSummariesProvider(peopleOrganizer.id).overrideWithValue(
      AsyncData(
        HostSavedAudienceSummaryPage(
          audiences: [
            HostSavedAudienceSummary(
              organizerId: peopleOrganizer.id,
              audienceId: 'trivia-regulars',
              name: 'Trivia regulars',
              status: 'active',
              isStatic: false,
              revision: 1,
              lastPreviewMatchCount: 61,
              lastPreviewAt: hostCampaignSentAt,
              updatedAt: hostCampaignSentAt,
            ),
          ],
          nextCursor: null,
        ),
      ),
    ),
    watchEventsForOrganizerProvider(
      peopleOrganizer.id,
    ).overrideWith((ref) => Stream.value([composeEvent])),
  ],
  builder: (context) => HostSendsScreen(
    initialSavedAudienceId: 'trivia-regulars',
    now: peopleNow,
  ),
);
