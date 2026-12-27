import type {EventDocument} from "../generated/firestoreAdminTypes";
import {programFunctionEvent, type ProgramFunction} from "../records/programEvents";

const at = (millis: number) => ({toMillis: () => millis,
  toDate: () => new Date(millis)} as FirebaseFirestore.Timestamp);

/**
 * The program event a test stores for one function. A test names only the
 * function's fields it cares about.
 * @param {object} fields The function's fields.
 * @return {EventDocument} The event, as the program callables write it.
 */
export function functionEvent(fields: Record<string, unknown> = {}):
  EventDocument & Record<string, unknown> {
  const defaults: ProgramFunction = {
    programId: "program-1", organizerId: "org-1", name: "Sangeet",
    startsAt: at(1_800_000_000_000), endsAt: at(1_800_010_000_000),
    venueName: "The Lawns", venueLocation: null, venueNotes: null,
    dressCode: null, instructions: null, invitationMode: "allGuests",
    checkInEnabled: true, expectedCount: null, checkedInCount: null,
    status: "scheduled", createdAt: at(1_790_000_000_000),
    updatedAt: at(1_790_000_000_000), anonymizedAt: null, revision: 1,
  };
  return {...programFunctionEvent({...defaults, ...fields}, "Asia/Kolkata")};
}
