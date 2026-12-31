import type {ControlEventRehearsalCallablePayload} from "../../../../functions/src/platform/generated/controlEventRehearsalCallablePayload";
import type {EventRehearsalBootstrapCallableResponse} from "../../../../functions/src/platform/generated/eventRehearsalBootstrapCallableResponse";
import {claimFirebaseConfigured} from "./firebaseConfig";
import {invokeWebsiteCallable} from "./runtime";

/**
 * The host's side of a demo night on /host/demo/: the same practice session
 * callables the Host app's dress rehearsal uses, as the account that started
 * it (organizer managers only). It moves synthetic guests and nothing else.
 */
export type DemoNightSession = EventRehearsalBootstrapCallableResponse;
export type DemoNightControl = ControlEventRehearsalCallablePayload;

export async function readDemoNight(sessionId: string): Promise<DemoNightSession> {
  return invokeWebsiteCallable<{sessionId: string}, DemoNightSession>(
    "getEventRehearsalBootstrap", {sessionId}, claimFirebaseConfigured, "Demo nights");
}

export async function controlDemoNight(payload: DemoNightControl): Promise<DemoNightSession> {
  return invokeWebsiteCallable<DemoNightControl, DemoNightSession>(
    "controlEventRehearsal", payload, claimFirebaseConfigured, "Demo nights");
}
