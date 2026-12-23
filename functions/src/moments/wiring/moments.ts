import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {onCall} from "firebase-functions/v2/https";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {programMomentSends} from "../../domain/programmes/momentSends";
import {appCheckCallableOptionsWithLimits} from
  "../../shared/callableOptions";
import {runOrganizerMomentRequest} from "../momentCallables";
import {ingestTravelLegWrite, runOrganizerMomentSweep} from
  "../momentSchedule";
import {buildMomentRunnerDeps} from "../momentWiring";

const momentCallableLimits = {timeoutSeconds: 60, maxInstances: 20};

export const runOrganizerMoment = onCall(
  appCheckCallableOptionsWithLimits(momentCallableLimits),
  (request) => runOrganizerMomentRequest(request,
    () => buildMomentRunnerDeps(programMomentSends))
);

export const organizerMomentSweep = onSchedule(
  {
    schedule: "every 5 minutes",
    timeoutSeconds: 540,
    maxInstances: 1,
    // Scheduler wall clock only — quiet hours use each scope's own tz.
    timeZone: "Asia/Kolkata",
  },
  () => runOrganizerMomentSweep(buildMomentRunnerDeps(programMomentSends))
);

export const programTravelLegMoments = onDocumentWritten(
  {document: "programTravelLegs/{legId}", retry: true},
  (event) => ingestTravelLegWrite(event,
    () => buildMomentRunnerDeps(programMomentSends))
);
