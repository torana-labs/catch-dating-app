import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {campaignIdFor, campaignName} from "../../../shared/domain/partnerWording";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import type {PartnerAccess} from "../api/salesPartnerAccess";
import type {SalesPartnerWordingApi} from "../api/salesPartnerWording";
import {useSalesPartnerWordingController} from "./useSalesPartnerWordingController";

const access: PartnerAccess = {
  organizerId: "host-one",
  assignment: {partnerUid: "partner", state: "accepted", revision: 2, reviewAt: "2026-11-25T12:00:00.000Z",
    expiresAt: "2026-12-10T12:00:00.000Z", updatedAt: "2026-11-20T12:00:00.000Z"},
  membership: {partnerUid: "partner", displayName: "Example partner", state: "active", revision: 4,
    expiresAt: "2027-02-01T12:00:00.000Z"},
  permissions: [{grantId: "grant-one", revision: 2, state: "active", campaignId: "spring-launch", channel: "email",
    assetIds: ["words"], expiresAt: "2026-12-01T12:00:00.000Z"}],
  evaluatedAt: "2026-11-22T12:00:00.000Z",
};
const checked = {partnerUid: "partner", organizerId: "host-one", campaignId: "spring-launch", channel: "email",
  assetIds: ["words"], grantId: "grant-one", expectedMembershipRevision: 4, expectedGrantRevision: 0,
  sourceHash: "a".repeat(64), expiresBefore: "2026-12-10T12:00:00.000Z",
  assets: [{assetId: "words", kind: "cta", text: "Shall we talk?", validUntil: "2026-12-10T12:00:00.000Z"}]};
const api = {choices: vi.fn(), preview: vi.fn(), approve: vi.fn(), end: vi.fn()};
const refused = (code: string) => Object.assign(new Error("server words"), {code: `functions/${code}`});
afterEach(cleanup);
beforeEach(() => {
  for (const mock of Object.values(api)) mock.mockReset();
  api.choices.mockResolvedValue([]); api.preview.mockResolvedValue(checked);
  api.approve.mockResolvedValue({}); api.end.mockResolvedValue({});
});
function fixture(choosing = false) {
  const {wrapper, client} = createQueryHarness();
  const invalidated = vi.spyOn(client, "invalidateQueries");
  const hook = renderHook(({actor}) => useSalesPartnerWordingController(actor, "host-one", access, choosing,
    api as SalesPartnerWordingApi), {wrapper, initialProps: {actor: "admin"}});
  return {...hook, invalidated};
}

it("approves exactly what was checked, then reads the partner's access again", async () => {
  const {result, invalidated} = fixture();
  await act(async () => {await result.current.check("Spring launch!", "email", ["words"]);});
  expect(api.preview).toHaveBeenCalledWith({partnerUid: "partner", organizerId: "host-one", campaignId: "spring-launch",
    channel: "email", assetIds: ["words"]});
  await act(async () => {expect(await result.current.approve("2026-12-01T12:00:00.000Z", " They asked ")).toBe(true);});
  expect(api.approve.mock.calls[0][0]).toEqual({requestId: expect.any(String), partnerUid: "partner", organizerId: "host-one",
    campaignId: "spring-launch", channel: "email", assetIds: ["words"], expectedMembershipRevision: 4,
    expectedGrantRevision: 0, sourceHash: checked.sourceHash, expiresAt: "2026-12-01T12:00:00.000Z", reason: "They asked"});
  expect(result.current.preview).toBeNull();
  expect(invalidated).toHaveBeenCalled();
});

it("approves nothing that was not checked", async () => {
  const {result} = fixture();
  await act(async () => {expect(await result.current.approve("2026-12-01T12:00:00.000Z", "They asked")).toBe(false);});
  await act(async () => {await result.current.check("!!!", "email", ["words"]);});
  expect(result.current.error).toMatch(/letters or numbers/u);
  await act(async () => {await result.current.check("Spring", "email", []);});
  expect(result.current.error).toMatch(/at least one/u);
  expect(api.preview).not.toHaveBeenCalled(); expect(api.approve).not.toHaveBeenCalled();
});

it("asks for a new check when the wording changed before it was approved", async () => {
  api.approve.mockRejectedValue(refused("failed-precondition"));
  const {result} = fixture();
  await act(async () => {await result.current.check("Spring", "email", ["words"]);});
  await act(async () => {await result.current.approve("2026-12-01T12:00:00.000Z", "They asked");});
  expect(result.current.preview).toBeNull();
  expect(result.current.unconfirmed).toBe(false);
  expect(result.current.error).toMatch(/Check the wording again/u);
});

it("repeats the same request when an approval is not confirmed", async () => {
  api.approve.mockRejectedValueOnce(new Error("offline"));
  const {result} = fixture();
  await act(async () => {await result.current.check("Spring", "email", ["words"]);});
  await act(async () => {await result.current.approve("2026-12-01T12:00:00.000Z", "They asked");});
  expect(result.current.unconfirmed).toBe(true);
  await act(async () => {expect(await result.current.end(access.permissions![0], "Something else")).toBe(false);});
  await act(async () => {expect(await result.current.retry()).toBe(true);});
  expect(api.approve.mock.calls[1][0]).toBe(api.approve.mock.calls[0][0]);
  expect(api.end).not.toHaveBeenCalled(); expect(result.current.unconfirmed).toBe(false);
});

it("ends a permission at the revisions it read, once", async () => {
  let finish!: (value: unknown) => void;
  api.end.mockImplementationOnce(() => new Promise((resolve) => {finish = resolve;}));
  const {result} = fixture(); let done!: Promise<boolean>;
  await act(async () => {done = result.current.end(access.permissions![0], "It ended"); await result.current.end(access.permissions![0], "Again");});
  await act(async () => {finish({}); expect(await done).toBe(true);});
  expect(api.end).toHaveBeenCalledTimes(1);
  expect(api.end.mock.calls[0][0]).toMatchObject({partnerUid: "partner", grantId: "grant-one", expectedMembershipRevision: 4,
    expectedGrantRevision: 2, reason: "It ended"});
});

it("loads wording to choose from only while choosing, and says when it can't", async () => {
  fixture(); expect(api.choices).not.toHaveBeenCalled();
  api.choices.mockRejectedValue(new Error("offline"));
  const {result} = fixture(true);
  await waitFor(() => expect(result.current.choicesError).toMatch(/could not load/u));
});

it("forgets a check and an unconfirmed change when someone else signs in", async () => {
  api.approve.mockRejectedValueOnce(new Error("offline"));
  const {result, rerender} = fixture();
  await act(async () => {await result.current.check("Spring", "email", ["words"]);});
  await act(async () => {await result.current.approve("2026-12-01T12:00:00.000Z", "They asked");});
  rerender({actor: "someone-else"});
  expect(result.current.preview).toBeNull(); expect(result.current.unconfirmed).toBe(false);
});

it("keeps a campaign's name readable both ways", () => {
  expect(campaignIdFor("  Été 2026: launch ")).toBe("e-te-2026-launch");
  expect(campaignName("spring-launch")).toBe("Spring launch");
});
