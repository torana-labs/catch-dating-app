import {setupCallableDependencies, type PublicationCallableDependencies} from "../../../domain/events/progressiveSetup/callables";
import {prepareNewEventSuccessPlan} from "../../../domain/live/eventSuccessPlan";
import {armDefaultMomentsOnPublish} from "../../../domain/live/publishMoments";

/**
 * What publishing an event needs from the live event: its plan, and the
 * messages the organizer sends for every event. setEventPublication and
 * approveEventPlan both publish with it.
 */
export const publicationDependencies: PublicationCallableDependencies = {
  ...setupCallableDependencies,
  service: (db) => ({
    ...setupCallableDependencies.service(db),
    prepareNewPlan: prepareNewEventSuccessPlan,
  }),
  armDefaultMoments: armDefaultMomentsOnPublish,
};
