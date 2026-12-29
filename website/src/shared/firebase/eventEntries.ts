import type {ManageEventEntryCallablePayload} from "../../../../functions/src/platform/generated/manageEventEntryCallablePayload";
import type {ManageEventEntryCallableResponse} from "../../../../functions/src/platform/generated/manageEventEntryCallableResponse";
import {claimFirebaseConfigured} from "./firebaseConfig";
import {invokeWebsiteCallable} from "./runtime";

export type EventEntryView = ManageEventEntryCallableResponse;

/** A booked guest's pair or team: see it, start one, join one from its link, or leave it. */
export function manageWebsiteEventEntry(payload: ManageEventEntryCallablePayload): Promise<EventEntryView> {
  return invokeWebsiteCallable("manageEventEntry", payload, claimFirebaseConfigured, "Teams");
}
