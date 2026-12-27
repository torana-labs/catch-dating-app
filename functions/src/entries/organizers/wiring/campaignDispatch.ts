import {expr, projectID} from "firebase-functions/params";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {readProgramGuestPhone} from
  "../../../domain/programmes/campaignAudience";
import {
  campaignDispatchPlatformDeps,
  type DispatcherDeps,
  dispatchDueOrganizerCampaigns,
  dispatchOrganizerCampaignHandler,
} from "../../../domain/messaging/organizerCampaignDispatcher";
import {metaWhatsappAppSecret, organizerWhatsappAccessTokens} from
  "../../../domain/messaging/organizerMessagingSetup";
import {organizerManagers} from "../../../platform/callables/policies";
import {validateOrganizerCampaignActionCallablePayload} from
  "../../../platform/generated/validators/organizerCampaignActionInput";
import {callableAsWhatsappReader} from "../../../platform/callables/callable";

export const campaignDispatchDeps: DispatcherDeps = {
  ...campaignDispatchPlatformDeps,
  readProgramGuestPhone,
};

const dispatcherCallableLimits = {
  timeoutSeconds: 540,
  maxInstances: 10,
  concurrency: 1,
};

export const dispatchOrganizerCampaign = callableAsWhatsappReader(
  [metaWhatsappAppSecret, organizerWhatsappAccessTokens],
  dispatcherCallableLimits,
  {
    name: "dispatchOrganizerCampaign",
    policy: organizerManagers,
    input: validateOrganizerCampaignActionCallablePayload,
    handler: (request) =>
      dispatchOrganizerCampaignHandler(request, campaignDispatchDeps),
  },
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
