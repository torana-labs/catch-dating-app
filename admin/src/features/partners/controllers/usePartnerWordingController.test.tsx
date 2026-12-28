import {cleanup, renderHook, waitFor} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import type {PartnerWordingGrant} from "../api/partnerRepository";
import {usePartnerWordingController} from "./usePartnerWordingController";

const grant: PartnerWordingGrant = {grantId: "grant-one", revision: 1, organizerId: "host", campaignId: "spring-launch",
  channel: "email", expiresAt: new Date(Date.now() + 86_400_000).toISOString()};
const words = {...grant, assets: [{assetId: "words", kind: "cta", text: "Shall we talk?", validUntil: grant.expiresAt}]};
afterEach(cleanup);
function use(read: () => Promise<typeof words>, {open = true, session = true} = {}) {
  const {wrapper} = createQueryHarness();
  return renderHook(() => usePartnerWordingController({actorUid: "partner", grant, open, isCurrentSession: () => session, read}), {wrapper});
}

it("reads the words only once they are opened", async () => {
  const read = vi.fn().mockResolvedValue(words);
  const {result: closed} = use(read, {open: false});
  expect(read).not.toHaveBeenCalled(); expect(closed.current.assets).toBeNull();
  const {result} = use(read);
  await waitFor(() => expect(result.current.assets).toEqual(words.assets));
});

it("shows no words after the permission or the session ends", async () => {
  const past = {...words, expiresAt: new Date(Date.now() - 1000).toISOString()};
  const {result: over} = use(() => Promise.resolve(past));
  await waitFor(() => expect(over.current.ended).toBe(true));
  expect(over.current.assets).toBeNull();
  const read = vi.fn().mockResolvedValue(words);
  const {result: away} = use(read, {session: false});
  await waitFor(() => expect(away.current.ended).toBe(true));
  expect(away.current.assets).toBeNull();
});

it("tells a refusal from a failed read", async () => {
  const {result: refused} = use(() => Promise.reject(Object.assign(new Error("server words"), {code: "functions/permission-denied"})));
  await waitFor(() => expect(refused.current.error).toMatch(/can't use this wording any more/u));
  const {result: failed} = use(() => Promise.reject(Object.assign(new Error("internal"), {code: "functions/internal"})));
  await waitFor(() => expect(failed.current.error).toBe("This wording could not load. Try again."));
});
