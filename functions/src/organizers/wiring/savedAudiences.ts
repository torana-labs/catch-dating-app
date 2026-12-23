import {onCall} from "firebase-functions/v2/https";
import {appCheckCallableOptionsWithLimits} from
  "../../shared/callableOptions";
import {organizerApplicationAccess} from "../organizerApplicationAccess";
import {
  previewOrganizerSavedAudienceHandler,
  savedAudienceCallableLimits,
  savedAudienceDefaultDeps,
  type SavedAudiencePreviewDeps,
} from "../organizerSavedAudiences";

export const savedAudiencePreviewDeps: SavedAudiencePreviewDeps = {
  ...savedAudienceDefaultDeps,
  applicationAccess: organizerApplicationAccess,
};

export const previewOrganizerSavedAudience = onCall(
  appCheckCallableOptionsWithLimits(savedAudienceCallableLimits),
  (request) => previewOrganizerSavedAudienceHandler(request,
    savedAudiencePreviewDeps),
);
