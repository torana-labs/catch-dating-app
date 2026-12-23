import {onCall} from "firebase-functions/v2/https";
import {readProgramAudience} from "../../domain/programmes/campaignAudience";
import {appCheckCallableOptionsWithLimits} from
  "../../shared/callableOptions";
import {
  approveOrganizerCampaignHandler,
  campaignCallableLimits,
  type CampaignDeps,
  campaignPlatformDeps,
  previewOrganizerCampaignHandler,
  upsertOrganizerCampaignHandler,
} from "../organizerCampaigns";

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
