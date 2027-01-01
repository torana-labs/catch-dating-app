import {describe, expect, it} from "vitest";
import {fixtureCaller, scriptedTryItClient, workspaceFixtures} from "../../../stories/fixtures/tryItCommands";
import {nightPlanFixtures} from "../../../stories/fixtures/nightPlanCommands";
import {createTryItFrame, emptyTryItFrameState, type TryItFrameState, type TryItStep} from "./tryItFrame";

/** The smallest tool the frame can carry: one command, one stage of its own. */
function smallTool(client: ReturnType<typeof scriptedTryItClient>) {
  let key = 0;
  const frame = createTryItFrame<TryItFrameState & {readonly typed: string}>({
    client,
    newKey: () => `web_key${String(++key).padStart(12, "0")}`,
    initial: {...emptyTryItFrameState, typed: ""},
    run: () => step.preview(),
    reset: () => ({typed: ""}),
  });
  const action = frame.action("night.plan");
  const step: TryItStep = {
    async preview(attempt = 1) {
      const response = await frame.call(step, false, attempt, () => action.preview({format: "run", guestCount: 12}));
      if (response) frame.set({busy: false, stage: {name: "mine"}});
    },
    apply: () => step.preview(),
    restart: action.restart,
  };
  return {frame, flow: frame.flow, state: frame.state};
}

describe("the frame every try-it tool runs on", () => {
  it("takes a visitor with no phone through the account step and the private profile to the tool's own command", async () => {
    const client = scriptedTryItClient({"workspace.ensure": {preview: [workspaceFixtures.previewNew], apply: [workspaceFixtures.applied]},
      "night.plan": {preview: [nightPlanFixtures.previewed]}}, null);
    let confirmed = false;
    const {frame, flow, state} = smallTool({...client, caller: async () => confirmed ? fixtureCaller : null});
    await frame.begin();
    expect(state().stage).toEqual({name: "account"});
    await flow.continueAccount();
    expect(state().fields).toEqual({brand: "brandRequired", city: "cityRequired"});
    flow.setBrand("  Driftwood   Bay Runners ");
    flow.setCity("in-mh-mumbai");
    await flow.continueAccount();
    expect(state()).toMatchObject({signIn: true, busy: false});
    confirmed = true;
    await flow.signedIn();
    expect(state().stage).toEqual({name: "workspace", summary: workspaceFixtures.previewNew.summary});
    await flow.confirmWorkspace();
    expect(state()).toMatchObject({busy: false, stage: {name: "mine"}});
    expect(client.calls.map((call) => `${call.commandId}:${call.mode}`)).toEqual(["workspace.ensure:preview", "workspace.ensure:apply", "night.plan:preview"]);
    expect(client.calls[0].input).toEqual({organizerName: "Driftwood Bay Runners", marketId: "in-mh-mumbai"});
  });

  it("previews a changed result again at most twice, then stops, and a retry keeps the key", async () => {
    const client = scriptedTryItClient({"night.plan": {preview: [{problem: "changed"}, {problem: "changed"}, {problem: "changed"}, nightPlanFixtures.previewed]}});
    const {frame, flow, state} = smallTool(client);
    await frame.begin();
    expect(state()).toMatchObject({busy: false, stage: {name: "problem", reason: "changed"}});
    expect(client.calls).toHaveLength(3);
    await flow.retry();
    expect(state().stage).toEqual({name: "mine"});
    expect(new Set(client.calls.map((call) => call.idempotencyKey)).size).toBe(1);
  });

  it("goes back to the account step when the sign-in or the profile is gone", async () => {
    for (const problem of ["sign_in", "no_workspace"] as const) {
      const {frame, state} = smallTool(scriptedTryItClient({"night.plan": {preview: [{problem}]}}));
      await frame.begin();
      expect(state().stage).toEqual({name: "account"});
    }
  });

  it("drops an answer that arrives after starting over", async () => {
    let answer: () => void = () => undefined;
    const client = scriptedTryItClient({"night.plan": {preview: [nightPlanFixtures.previewed]}});
    const slow = {...client, call: async (...args: Parameters<typeof client.call>) => {
      await new Promise<void>((resolve) => {answer = resolve;});
      return client.call(...args);
    }} as typeof client;
    const {frame, flow, state} = smallTool(slow);
    const run = frame.begin();
    await new Promise((resolve) => setTimeout(resolve, 0));
    flow.startOver();
    answer();
    await run;
    expect(state()).toMatchObject({busy: false, stage: {name: "start"}});
  });
});
