import {onCall} from "firebase-functions/v2/https";
import {armDefaultMomentsOnPublish} from "../../domain/live/publishMoments";
import {appCheckCallableOptions} from "../../shared/callableOptions";
import {
  type PublicationCallableDependencies,
  setEventPublicationHandler,
  setupCallableDependencies,
} from "../progressiveSetup/callables";

const publicationDependencies: PublicationCallableDependencies = {
  ...setupCallableDependencies,
  armDefaultMoments: armDefaultMomentsOnPublish,
};

export const setEventPublication = onCall(appCheckCallableOptions,
  (request) => setEventPublicationHandler(request, publicationDependencies));
