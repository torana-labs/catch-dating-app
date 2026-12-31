import type {ManageOrganizerFormPaymentConnectionCallablePayload} from "../../../../functions/src/platform/generated/manageOrganizerFormPaymentConnectionCallablePayload";
import type {ManageOrganizerFormPaymentConnectionCallableResponse} from "../../../../functions/src/platform/generated/manageOrganizerFormPaymentConnectionCallableResponse";
import {claimFirebaseConfigured} from "./firebaseConfig";
import {invokeWebsiteCallable} from "./runtime";

/**
 * Connecting an organizer's own Razorpay account, the same callable the Host
 * app's Getting paid uses. `begin` answers a one-use Razorpay sign-in link;
 * `list` says where each connection stands. No merchant credential comes back.
 */
export type OrganizerPaymentConnections = ManageOrganizerFormPaymentConnectionCallableResponse;

export function manageOrganizerPaymentConnection(organizerId: string,
  action: "begin" | "list"): Promise<OrganizerPaymentConnections> {
  const payload: ManageOrganizerFormPaymentConnectionCallablePayload = {organizerId, action, connectionId: null};
  return invokeWebsiteCallable("manageOrganizerFormPaymentConnection", payload, claimFirebaseConfigured, "Razorpay connections");
}
