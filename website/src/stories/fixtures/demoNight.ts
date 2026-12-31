import type {DemoNightSession} from "../../shared/firebase/firebase";

/** A practice session as its host reads it, with made-up guests: only what the demo desk uses. */
export function demoNightSession({step, revision = 0, status = "running", help = 0}: {
  step: number; revision?: number; status?: DemoNightSession["session"]["status"]; help?: number;
}): DemoNightSession {
  const names = ["Kabir", "Leela", "Omar", "Tara"];
  return {
    session: {id: "demoSession0001", status, activeStepIndex: step, runtimeRevision: revision},
    actors: names.map((displayName, index) => ({actorId: `guest-${index}`, displayName,
      status: index === 0 ? "present" : "expected", helpRequested: index < help})),
  } as unknown as DemoNightSession;
}
