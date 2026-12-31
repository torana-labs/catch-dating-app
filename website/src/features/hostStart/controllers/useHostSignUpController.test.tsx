import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, beforeEach, describe, expect, it} from "vitest";
import {hostStartCopy} from "../../../content/hostStart";
import {scriptedHostStart} from "../../../stories/fixtures/hostStart";
import {scriptedTryItClient, workspaceFixtures} from "../../../stories/fixtures/tryItCommands";
import {WebsiteQueryProvider} from "../../../shared/query/queryClient";
import {signedInHintKey} from "../../account/model/signInModel";
import {createHostStartClient, HostStartError} from "../model/hostStartClient";
import {provideHostStartClient} from "../model/hostStartClientContext";
import {hostStartProblemLines, useHostSignUpController} from "./useHostSignUpController";

beforeEach(() => window.localStorage.clear());
afterEach(cleanup);
const start = (client: Parameters<typeof provideHostStartClient>[0]) => renderHook(() => useHostSignUpController(), {
  wrapper: ({children}: {children: ReactNode}) => <WebsiteQueryProvider>{provideHostStartClient(client, children)}</WebsiteQueryProvider>});

describe("the sign-up's steps", () => {
  it("stays on the phone number for a new visitor, and for an account without one", async () => {
    expect(start(scriptedHostStart().client).result.current.stage.name).toBe("contact");
    window.localStorage.setItem(signedInHintKey, "1");
    const {result} = start(scriptedHostStart({caller: {uid: "uidGuest", phoneNumber: null}}).client);
    await waitFor(() => expect(result.current.pending).toBe(false));
    expect(result.current.stage.name).toBe("contact");
  });

  it("stays on the details when the page can't be made, and says why", async () => {
    window.localStorage.setItem(signedInHintKey, "1");
    const commands = scriptedTryItClient({"workspace.ensure": {preview: [{problem: "market_not_open"}]}});
    const {result} = start({...scriptedHostStart().client, ...createHostStartClient({commands, organizers: async () => []})});
    await waitFor(() => expect(result.current.stage.name).toBe("details"));
    act(() => {
      result.current.setDetail("brand", "Driftwood Bay Runners");
      result.current.setDetail("cityId", "in-mh-mumbai");
      result.current.setDetail("format", "socialRun");
    });
    act(() => result.current.submitDetails());
    await waitFor(() => expect(result.current.failure).not.toBeNull());
    expect(result.current.stage.name).toBe("details");
    expect(hostStartProblemLines(result.current.failure!)).toEqual([hostStartCopy.problems.market_not_open]);
  });

  it("previews again when the page changed between its preview and its save, once", async () => {
    const commands = scriptedTryItClient({"workspace.ensure": {preview: [workspaceFixtures.previewNew, workspaceFixtures.previewExisting],
      apply: [{problem: "changed"}]}});
    const client = createHostStartClient({commands, organizers: async () => []});
    await expect(client.createOrganizer({organizerName: "Driftwood Bay Runners", marketId: "in-mh-mumbai"})).resolves.toMatchObject({name: "Driftwood Bay Runners"});
    expect(commands.calls.map(({mode}) => mode)).toEqual(["preview", "apply", "preview"]);
  });

  it("words a problem it doesn't know as a plain failure", () => {
    expect(hostStartProblemLines(new HostStartError("not_ready"))).toEqual([hostStartCopy.problems.failed]);
    expect(hostStartProblemLines(new HostStartError("failed", ["A new event needs a name."]))).toEqual(["A new event needs a name."]);
  });
});
