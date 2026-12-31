import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, expect, it, vi} from "vitest";

const api = vi.hoisted(() => ({invoke: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({invokeTryItCommand: api.invoke, readTryItCaller: vi.fn()}));
import {newOrganizerCities, useNewOrganizerController} from "./useNewOrganizerController";

const hash = "a".repeat(64);
const reply = (status: string) => ({commandId: "workspace.ensure", status, previewHash: hash,
  summary: {headline: "This creates your private organizer profile.", lines: ["Only you can see it."]}});
const cityId = newOrganizerCities[0].id;

function open(onCreated = vi.fn()) {
  const wrapper = ({children}: {children: ReactNode}) =>
    <QueryClientProvider client={new QueryClient()}>{children}</QueryClientProvider>;
  return {onCreated, ...renderHook(({uid}: {uid: string}) => useNewOrganizerController(uid, onCreated),
    {wrapper, initialProps: {uid: "member"}})};
}
function fill(result: {current: ReturnType<typeof useNewOrganizerController>}) {
  act(() => {
    result.current.setName(" Harbor Lane Runners ");
    result.current.setCity(cityId);
  });
}

afterEach(() => {
  cleanup();
  api.invoke.mockReset();
});

it("asks for a name and a city before sending anything", () => {
  const {result} = open();
  act(() => result.current.review());
  expect(result.current.missing.name).toBe(true);
  expect(api.invoke).not.toHaveBeenCalled();
});

it("shows what will be created, then creates exactly that with the same key", async () => {
  const {result, onCreated} = open();
  fill(result);
  api.invoke.mockResolvedValueOnce(reply("previewed"));
  act(() => result.current.review());
  await waitFor(() => expect(result.current.summary?.lines).toEqual(["Only you can see it."]));
  expect(onCreated).not.toHaveBeenCalled();
  api.invoke.mockResolvedValueOnce(reply("applied"));
  act(() => result.current.create());
  await waitFor(() => expect(onCreated).toHaveBeenCalledTimes(1));
  const [[callable, preview], [, apply]] = api.invoke.mock.calls;
  expect(callable).toBe("ensureTryItWorkspace");
  expect(preview).toMatchObject({mode: "preview", surface: "website", input: {organizerName: "Harbor Lane Runners", marketId: cityId}});
  expect(apply).toMatchObject({mode: "apply", idempotencyKey: preview.idempotencyKey, input: preview.input,
    confirm: {commandId: "workspace.ensure", previewHash: hash}});
});

it("words a refusal, and starts a new request after going back", async () => {
  const {result} = open();
  fill(result);
  api.invoke.mockRejectedValueOnce(Object.assign(new Error("x"), {code: "functions/failed-precondition",
    details: {reason: "multiple_organizers"}}));
  act(() => result.current.review());
  await waitFor(() => expect(result.current.problem).toBe("severalOrganizers"));
  api.invoke.mockResolvedValue(reply("previewed"));
  act(() => result.current.review());
  await waitFor(() => expect(result.current.summary).not.toBeNull());
  act(() => result.current.back());
  await waitFor(() => expect(result.current.summary).toBeNull());
  act(() => result.current.review());
  await waitFor(() => expect(result.current.summary).not.toBeNull());
  const keys = api.invoke.mock.calls.map(([, payload]) => payload.idempotencyKey);
  expect(keys[1]).toBe(keys[0]);
  expect(keys[2]).not.toBe(keys[0]);
});

it("starts over for another account", async () => {
  const {result, rerender} = open();
  fill(result);
  api.invoke.mockResolvedValue(reply("previewed"));
  act(() => result.current.review());
  await waitFor(() => expect(result.current.summary).not.toBeNull());
  rerender({uid: "other"});
  await waitFor(() => expect(result.current.summary).toBeNull());
  expect(result.current.name).toBe("");
});
