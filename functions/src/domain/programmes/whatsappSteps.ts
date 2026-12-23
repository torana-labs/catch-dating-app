import {routeProgramWhatsappInbound} from
  "../../programs/programWhatsapp/inbound";
import type {ProgramWhatsappSteps} from "../messaging/programWhatsapp";
import {recordHouseholdStop} from "./householdConsent";

export const programWhatsappSteps: ProgramWhatsappSteps = {
  recordHouseholdStop: (db, householdId, now) =>
    recordHouseholdStop(db, householdId, now, {keepExistingDecline: false}),
  routeInbound: routeProgramWhatsappInbound,
};
