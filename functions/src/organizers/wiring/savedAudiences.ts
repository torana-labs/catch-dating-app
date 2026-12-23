import {onCall} from "firebase-functions/v2/https";
import {appCheckCallableOptionsWithLimits} from
  "../../shared/callableOptions";
import {organizerApplicationAccess} from "../organizerApplicationAccess";
import {
  previewOrganizerSavedAudienceHandler,
  savedAudienceDefaultDeps,
  type SavedAudiencePreviewDeps,
} from "../organizerSavedAudiences";

const savedAudienceCallableLimits = {
  timeoutSeconds: 60,
  maxInstances: 30,
  concurrency: 40,
};

export const savedAudiencePreviewDeps: SavedAudiencePreviewDeps = {
  ...savedAudienceDefaultDeps,
  applicationAccess: organizerApplicationAccess,
};

export const previewOrganizerSavedAudience = onCall(
  appCheckCallableOptionsWithLimits(savedAudienceCallableLimits),
  (request) => previewOrganizerSavedAudienceHandler(request,
    savedAudiencePreviewDeps),
);
