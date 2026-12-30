import {armDefaultMomentsOnPublish} from "../../../domain/live/publishMoments";
import {prepareNewEventSuccessPlan} from "../../../domain/live/eventSuccessPlan";
import {
  type PublicationCallableDependencies,
  setEventPublicationHandler,
  setupCallableDependencies,
} from "../../../domain/events/progressiveSetup/callables";
import {eventManagers} from "../../../platform/callables/policies";
import {validateSetEventPublicationCallablePayload} from
  "../../../platform/generated/validators/setEventPublicationInput";
import {callable} from "../../../platform/callables/callable";

export const publicationDependencies: PublicationCallableDependencies = {
  ...setupCallableDependencies,
  service: (db) => ({
    ...setupCallableDependencies.service(db),
    prepareNewPlan: prepareNewEventSuccessPlan,
  }),
  armDefaultMoments: armDefaultMomentsOnPublish,
};

export const setEventPublication = callable({
  name: "setEventPublication",
  policy: eventManagers,
  input: validateSetEventPublicationCallablePayload,
  handler: (request) =>
    setEventPublicationHandler(request, publicationDependencies),
});
