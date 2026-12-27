import {readProgramAudience} from "../../../domain/programmes/campaignAudience";
import {
  approveOrganizerCampaignHandler,
  type CampaignDeps,
  campaignPlatformDeps,
  previewOrganizerCampaignHandler,
  upsertOrganizerCampaignHandler,
} from "../../../domain/messaging/organizerCampaigns";
import {organizerManagers} from "../../../platform/callables/policies";
import {validateUpsertOrganizerCampaignCallablePayload} from
  "../../../platform/generated/validators/upsertOrganizerCampaignInput";
import {callableWithLimits} from "../../../platform/callables/callable";
import {validateOrganizerCampaignActionCallablePayload} from
  "../../../platform/generated/validators/organizerCampaignActionInput";

const campaignCallableLimits = {
  timeoutSeconds: 60,
  maxInstances: 30,
  concurrency: 40,
};

export const campaignDeps: CampaignDeps = {
  ...campaignPlatformDeps,
  readProgramAudience,
};

export const upsertOrganizerCampaign = callableWithLimits(
  campaignCallableLimits,
  {
    name: "upsertOrganizerCampaign",
    policy: organizerManagers,
    input: validateUpsertOrganizerCampaignCallablePayload,
    handler: (request) => upsertOrganizerCampaignHandler(request, campaignDeps),
  },
);
export const previewOrganizerCampaign = callableWithLimits(
  campaignCallableLimits,
  {
    name: "previewOrganizerCampaign",
    policy: organizerManagers,
    input: validateOrganizerCampaignActionCallablePayload,
    handler: (request) =>
      previewOrganizerCampaignHandler(request, campaignDeps),
  },
);
export const approveOrganizerCampaign = callableWithLimits(
  campaignCallableLimits,
  {
    name: "approveOrganizerCampaign",
    policy: organizerManagers,
    input: validateOrganizerCampaignActionCallablePayload,
    handler: (request) =>
      approveOrganizerCampaignHandler(request, campaignDeps),
  },
);
