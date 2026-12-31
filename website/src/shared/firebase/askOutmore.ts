import type {AskOutmoreCallablePayload} from "../../../../functions/src/platform/generated/askOutmoreCallablePayload";
import type {AskOutmoreCallableResponse} from "../../../../functions/src/platform/generated/askOutmoreCallableResponse";
import {claimFirebaseConfigured} from "./firebaseConfig";
import {invokeWebsiteCallable} from "./runtime";

export type AskOutmoreQuestion = AskOutmoreCallablePayload;
export type AskOutmoreAnswer = AskOutmoreCallableResponse;

/** One question for Ask Outmore. Public: App Check, no sign-in, so it uses the runtime without Auth. */
export async function askOutmoreQuestion(payload: AskOutmoreQuestion): Promise<AskOutmoreAnswer> {
  return invokeWebsiteCallable<AskOutmoreQuestion, AskOutmoreAnswer>(
    "askOutmore", payload, claimFirebaseConfigured, "Questions", "public");
}
