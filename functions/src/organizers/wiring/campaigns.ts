import {onCall} from "firebase-functions/v2/https";
import {readProgramAudience} from "../../domain/programmes/campaignAudience";
import {appCheckCallableOptionsWithLimits} from
  "../../shared/callableOptions";
import {
  approveOrganizerCampaignHandler,
  type CampaignDeps,
  campaignPlatformDeps,
  previewOrganizerCampaignHandler,
  upsertOrganizerCampaignHandler,
} from "../organizerCampaigns";

const campaignCallableLimits = {
  timeoutSeconds: 60,
  maxInstances: 30,
  concurrency: 40,
};

export const campaignDeps: CampaignDeps = {
  ...campaignPlatformDeps,
  readProgramAudience,
};

export const upsertOrganizerCampaign = onCall(
  appCheckCallableOptionsWithLimits(campaignCallableLimits),
  (request) => upsertOrganizerCampaignHandler(request, campaignDeps),
);
export const previewOrganizerCampaign = onCall(
  appCheckCallableOptionsWithLimits(campaignCallableLimits),
  (request) => previewOrganizerCampaignHandler(request, campaignDeps),
);
export const approveOrganizerCampaign = onCall(
  appCheckCallableOptionsWithLimits(campaignCallableLimits),
  (request) => approveOrganizerCampaignHandler(request, campaignDeps),
);
