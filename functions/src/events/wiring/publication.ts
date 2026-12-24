import {armDefaultMomentsOnPublish} from "../../domain/live/publishMoments";
import {
  type PublicationCallableDependencies,
  setEventPublicationHandler,
  setupCallableDependencies,
} from "../progressiveSetup/callables";
import {eventManagers} from "../../platform/callables/policies";
import {validateSetEventPublicationCallablePayload} from
  "../../shared/generated/validators/setEventPublicationInput";
import {callable} from "../../platform/callables/callable";

const publicationDependencies: PublicationCallableDependencies = {
  ...setupCallableDependencies,
  armDefaultMoments: armDefaultMomentsOnPublish,
};

export const setEventPublication = callable({
  name: "setEventPublication",
  policy: eventManagers,
  input: validateSetEventPublicationCallablePayload,
  handler: (request) =>
    setEventPublicationHandler(request, publicationDependencies),
});
