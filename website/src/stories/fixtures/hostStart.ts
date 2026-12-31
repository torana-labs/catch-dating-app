import type {HostedOrganizerRow} from "../../shared/firebase/firebaseReadModels";
import type {TryItCaller} from "../../shared/firebase/firebase";
import type {SignInClient} from "../../features/account/model/signInClientContext";
import {createHostStartClient, type HostPaymentsState, type HostStartClient} from "../../features/hostStart/model/hostStartClient";
import {eventFixtures, fixtureEventId, fixtureOrganizerId, scriptedTryItClient, workspaceFixtures} from "./tryItCommands";

/** Signing up in the browser, answered without Firebase: fictional organizers only. */
export const hostStartCaller: TryItCaller = {uid: "uidDriftwood", phoneNumber: "+919812345678"};
export const hostedRunners: HostedOrganizerRow = {organizerId: fixtureOrganizerId, name: "Driftwood Bay Runners", isOwner: true};
export const hostedSupper: HostedOrganizerRow = {organizerId: "orgLanternLane", name: "Lantern Lane Supper Club", isOwner: true};
export const razorpayFixtureLink = "https://auth.razorpay.example/authorize?state=fixture";

type PlanCalls = Awaited<ReturnType<NonNullable<NonNullable<Parameters<typeof createHostStartClient>[0]>["plan"]>>>;
type PlanResponse = Awaited<ReturnType<PlanCalls["previewEventPlan"]>>;

export const planResponse = (status: PlanResponse["status"], patch: Partial<PlanResponse["result"]> = {}): PlanResponse => ({
  commandId: "event.plan", status, previewHash: "5".repeat(64), summary: {headline: "A private draft.", lines: []}, effects: [], next: [], receiptId: null,
  result: {organizerId: fixtureOrganizerId, eventId: status === "applied" ? fixtureEventId : null, draft: null, missing: null, reviewUrl: null,
    reasons: [], plan: null, problems: [], ...patch},
});

/** A sign-up whose commands answer at once; `calls` records what it sent. */
export function scriptedHostStart({organizers = [], payments = "none", caller = hostStartCaller, plan = {}}: {
  organizers?: readonly HostedOrganizerRow[]; payments?: HostPaymentsState; caller?: TryItCaller | null;
  plan?: Partial<PlanCalls>;
} = {}) {
  const commands = scriptedTryItClient({
    "workspace.ensure": {preview: [workspaceFixtures.previewNew], apply: [workspaceFixtures.applied]},
    "event.import-from-link": {preview: [eventFixtures.chooseEvent, eventFixtures.previewed], apply: [eventFixtures.applied]},
  }, caller);
  const planned: {call: "preview" | "save"; key: string; input: Parameters<PlanCalls["previewEventPlan"]>[1]}[] = [];
  let next = 0;
  const base = createHostStartClient({commands, organizers: async () => organizers, newKey: () => `web_key${String(++next).padStart(12, "0")}`,
    plan: async () => ({
      previewEventPlan: async (key, input) => {
        planned.push({call: "preview", key, input});
        return plan.previewEventPlan?.(key, input) ?? planResponse("previewed");
      },
      saveEventPlan: async (key, input, hash) => {
        planned.push({call: "save", key, input});
        return plan.saveEventPlan?.(key, input, hash) ?? planResponse("applied");
      },
    })});
  const client: HostStartClient = {...base, payments: async () => payments, connectPayments: async () => razorpayFixtureLink};
  return {client, commands, planned};
}

/** Any number gets a code, and any six digits confirm it. */
export const hostStartSignIn = (onConfirmed: () => void = () => undefined): SignInClient => ({
  beginPhoneVerification: async () => ({clear: () => undefined, confirm: async () => {
    onConfirmed();
    return {uid: hostStartCaller.uid} as never;
  }}),
});
