import {organizerApplicationAccess} from "../organizerApplicationAccess";
import {
  previewOrganizerSavedAudienceHandler,
  savedAudienceDefaultDeps,
  type SavedAudiencePreviewDeps,
} from "../organizerSavedAudiences";
import {organizerManagers} from "../../platform/callables/policies";
import {validatePreviewOrganizerSavedAudienceCallablePayload} from
  "../../shared/generated/validators/previewOrganizerSavedAudienceInput";
import {callableWithLimits} from "../../platform/callables/callable";

const savedAudienceCallableLimits = {
  timeoutSeconds: 60,
  maxInstances: 30,
  concurrency: 40,
};

export const savedAudiencePreviewDeps: SavedAudiencePreviewDeps = {
  ...savedAudienceDefaultDeps,
  applicationAccess: organizerApplicationAccess,
};

export const previewOrganizerSavedAudience = callableWithLimits(
  savedAudienceCallableLimits,
  {
    name: "previewOrganizerSavedAudience",
    policy: organizerManagers,
    input: validatePreviewOrganizerSavedAudienceCallablePayload,
    handler: (request) => previewOrganizerSavedAudienceHandler(request,
      savedAudiencePreviewDeps),
  },
);
