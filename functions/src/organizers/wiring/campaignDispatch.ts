import {expr, projectID} from "firebase-functions/params";
import {onCall} from "firebase-functions/v2/https";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {readProgramGuestPhone} from
  "../../domain/programmes/campaignAudience";
import {appCheckCallableOptionsWithSecrets} from
  "../../shared/callableOptions";
import {
  campaignDispatchPlatformDeps,
  type DispatcherDeps,
  dispatchDueOrganizerCampaigns,
  dispatchOrganizerCampaignHandler,
} from "../organizerCampaignDispatcher";
import {metaWhatsappAppSecret, organizerWhatsappAccessTokens} from
  "../organizerMessagingSetup";

export const campaignDispatchDeps: DispatcherDeps = {
  ...campaignDispatchPlatformDeps,
  readProgramGuestPhone,
};

const dispatcherCallableLimits = {
  timeoutSeconds: 540,
  maxInstances: 10,
  concurrency: 1,
};

export const dispatchOrganizerCampaign = onCall(
  {
    ...appCheckCallableOptionsWithSecrets(
      [metaWhatsappAppSecret, organizerWhatsappAccessTokens],
      dispatcherCallableLimits,
    ),
    serviceAccount:
      expr`catch-whatsapp-reader@${projectID}.iam.gserviceaccount.com`,
  },
  (request) => dispatchOrganizerCampaignHandler(request, campaignDispatchDeps),
);

export const dispatchScheduledOrganizerCampaigns = onSchedule(
  {
    schedule: "every 5 minutes",
    timeZone: "Asia/Kolkata",
    timeoutSeconds: 540,
    maxInstances: 1,
    secrets: [metaWhatsappAppSecret, organizerWhatsappAccessTokens],
    // Same reader identity as dispatchOrganizerCampaign: accessor only on the
    // token vault, never the connection writers' version-manager.
    serviceAccount:
      expr`catch-whatsapp-reader@${projectID}.iam.gserviceaccount.com`,
  },
  () => dispatchDueOrganizerCampaigns(campaignDispatchDeps),
);
