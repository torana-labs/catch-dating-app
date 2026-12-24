import type {Functions} from "firebase/functions";
import {expect, it, vi} from "vitest";
import {httpsCallable} from "./httpsCallable";

const sent = vi.hoisted(() => vi.fn(async (payload: unknown) => ({data: payload})));
vi.mock("firebase/functions", () => ({httpsCallable: () => sent}));

it("leaves out empty fields, which Firebase would send as null", async () => {
  await httpsCallable<unknown, unknown>({} as Functions, "adminListSample")({
    organizerId: "sample", cursor: undefined, note: null, filters: {city: undefined, live: false}, rows: [{id: "1", label: undefined}],
  });
  const payload = sent.mock.lastCall![0];
  expect(Object.keys(payload as object)).toEqual(["organizerId", "note", "filters", "rows"]);
  expect(payload).toStrictEqual({organizerId: "sample", note: null, filters: {live: false}, rows: [{id: "1"}]});
});
