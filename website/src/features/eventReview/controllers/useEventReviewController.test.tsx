import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import type {User} from "../../../shared/firebase/firebase";

const api = vi.hoisted(() => ({watch: vi.fn(), search: vi.fn(), place: vi.fn(), details: vi.fn(), publish: vi.fn(), booking: vi.fn(),
  organizer: vi.fn()}));
const rows = vi.hoisted(() => ({listeners: new Map<string, {next: (row: unknown) => void; fail: (error: Error) => void}>()}));
vi.mock("../../../shared/firebase/firebase", () => ({watchWebsiteAccountAuthState: api.watch, searchPlaces: api.search, readPlace: api.place,
  saveEventDetails: api.details, publishEvent: api.publish, openEventBooking: api.booking, saveOrganizerPage: api.organizer}));
vi.mock("../../../shared/firebase/firebaseReadModels", () => {
  const watch = (kind: string) => async (id: string, next: (row: unknown) => void, fail: (error: Error) => void) => {
    rows.listeners.set(`${kind}/${id}`, {next, fail});
    return () => rows.listeners.delete(`${kind}/${id}`);
  };
  return {watchEventSetup: watch("setup"), watchManagedEvent: watch("event"), watchManagedOrganizer: watch("organizer"),
    watchOrganizerSetupDefaults: watch("defaults")};
});
import {useEventReviewController} from "./useEventReviewController";

const hash = "a".repeat(64);
const start = Date.now() + 7 * 24 * 60 * 60_000;
const setup = (revision: number, extra: Record<string, unknown> = {}, details: Record<string, unknown> = {}) => ({summary: {
  eventId: "event-one", organizerId: "harbor", setupRevision: revision, name: "Harbor Lane Run", city: {marketId: "in-mh-mumbai"},
  timezone: "Asia/Kolkata", startTimeMillis: start, publicationState: "private", status: "active",
  publicationReadiness: {missing: []}, eventDetails: {endTimeMillis: start + 3_600_000, venueName: "Harbor Gate",
    meetingLocation: {name: "Harbor Gate", address: "1 Harbor Lane"}, admissionTerms: {capacityLimit: 30, priceInPaise: 0,
      currency: "INR", cancellationPolicyId: "notApplicable"}, eventFormat: {activityKind: "dinner"}, ...details}, ...extra}});
const organizer = {name: "Harbor Lane Runners", ownerUserId: "member", appVisibility: "discoverable"};
const refused = (code: string, reason?: string) =>
  Object.assign(new Error(code), {code: `functions/${code}`, details: reason ? {reason} : undefined});

let signIn: (user: User | null) => void = () => undefined;

function open(search = "?eventId=event-one") {
  vi.stubGlobal("location", {...window.location, search});
  const wrapper = ({children}: {children: ReactNode}) =>
    <QueryClientProvider client={new QueryClient()}>{children}</QueryClientProvider>;
  return renderHook(() => useEventReviewController(), {wrapper});
}
async function send(path: string, row: unknown) {
  await waitFor(() => expect(rows.listeners.has(path)).toBe(true));
  act(() => rows.listeners.get(path)!.next(row));
}
async function openDraft(row: unknown = setup(3), organizerRow: unknown = organizer) {
  const hook = open();
  act(() => signIn({uid: "member"} as User));
  await send("setup/event-one", row);
  await send("organizer/harbor", organizerRow);
  await send("defaults/harbor", {view: {preferencesHash: hash}});
  return hook.result;
}

beforeEach(() => {
  rows.listeners.clear();
  api.watch.mockImplementation((listener: (user: User | null) => void) => {
    signIn = listener;
    return () => undefined;
  });
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.resetAllMocks();
});

it("reads nothing without a link or a signed-in member, and names neither event when refused", async () => {
  expect(open("").result.current.phase).toBe("notFound");
  const {result} = open();
  expect(result.current.phase).toBe("loading");
  act(() => signIn(null));
  expect(result.current.phase).toBe("signedOut");
  expect(rows.listeners.size).toBe(0);
  act(() => signIn({uid: "stranger"} as User));
  await waitFor(() => expect(rows.listeners.has("setup/event-one")).toBe(true));
  act(() => rows.listeners.get("setup/event-one")!.fail(Object.assign(new Error("no"), {code: "permission-denied"})));
  expect(result.current.phase).toBe("notFound");
});

it("shows a draft that appears after the page opened", async () => {
  const result = await openDraft(null as never).catch(() => null);
  expect(result).toBeNull();
  await send("setup/event-one", setup(1));
  await waitFor(() => expect(rows.listeners.has("organizer/harbor")).toBe(true));
});

it("publishes the revision on screen once, then waits for it to show", async () => {
  const result = await openDraft();
  await waitFor(() => expect(result.current.canPublish).toBe(true));
  api.publish.mockResolvedValue({setupRevision: 4});
  act(() => {
    result.current.publish();
  });
  await waitFor(() => expect(result.current.settling).toBe(true));
  expect(api.publish).toHaveBeenCalledExactlyOnceWith(expect.objectContaining({organizerId: "harbor", eventId: "event-one",
    expectedSetupRevision: 3, publicationState: "published"}));
  expect(result.current.canPublish).toBe(false);
  expect(result.current.publishing).toBe(true);
  await send("setup/event-one", setup(4, {publicationState: "published"}));
  expect(result.current.phase).toBe("published");
  expect(result.current.publishing).toBe(false);
});

it("says why publishing was refused", async () => {
  const result = await openDraft();
  for (const [error, reason] of [[refused("aborted"), "changed"], [refused("failed-precondition", "organizer_schedule_conflict"), "clash"],
    [refused("internal"), "failed"]] as const) {
    api.publish.mockRejectedValueOnce(error);
    act(() => result.current.publish());
    await waitFor(() => expect(result.current.publishFailed).toBe(reason));
  }
});

it("saves the picked place in one search session, keeping the arrival notes", async () => {
  const result = await openDraft(setup(3, {publicationReadiness: {missing: ["venue"]}},
    {meetingLocation: {name: "Old Gate", notes: "By the clock"}}));
  expect(result.current.canPublish).toBe(false);
  const picked = {placeId: "place-one", mainText: "Harbor Gate", secondaryText: "Mumbai", description: "Harbor Gate, Mumbai"};
  api.search.mockResolvedValue([picked]);
  act(() => result.current.searchPlace("Harbor Gate"));
  await waitFor(() => expect(result.current.search.results).toEqual([picked]));
  const {sessionToken} = api.search.mock.calls[0][0];
  expect(api.search.mock.calls[0][0]).toMatchObject({input: "Harbor Gate", countryIsoCode: "IN"});
  api.place.mockResolvedValue({placeId: "place-one", displayName: "Harbor Gate", formattedAddress: "1 Harbor Lane", latitude: 18.9,
    longitude: 72.8});
  api.details.mockResolvedValue({setupRevision: 4});
  act(() => result.current.choosePlace(picked));
  await waitFor(() => expect(result.current.settling).toBe(true));
  expect(api.place).toHaveBeenCalledExactlyOnceWith({placeId: "place-one", sessionToken});
  expect(api.details.mock.calls[0][0]).toMatchObject({expectedSetupRevision: 3, reviewedDefaultsHash: hash, details: {venue: {mode: "set",
    value: {name: "Harbor Gate", address: "1 Harbor Lane", placeId: "place-one", notes: "By the clock"}}}});
  expect(result.current.search.results).toBeNull();
});

it("saves the organizer's words before making its page public, and only for its owner", async () => {
  const hidden = {...organizer, appVisibility: "hidden"};
  const result = await openDraft(setup(3, {publicationReadiness: {missing: ["organizerVisibility"]}}), hidden);
  expect(result.current.canPublish).toBe(false);
  api.organizer.mockResolvedValue({});
  const fields = {description: "Sunday runs.", area: "Harbor"};
  act(() => result.current.makePublic(fields));
  await waitFor(() => expect(api.organizer).toHaveBeenCalledTimes(2));
  expect(api.organizer.mock.calls.map(([call]) => call.fields)).toEqual([fields, {publicListingEnabled: true}]);
  await send("organizer/harbor", organizer);
  await waitFor(() => expect(result.current.canPublish).toBe(true));
  api.organizer.mockRejectedValueOnce(refused("failed-precondition", "import_verification_required"));
  act(() => result.current.makePublic(fields));
  await waitFor(() => expect(result.current.publicFailed).toBe("verify"));
  await send("organizer/harbor", {...hidden, ownerUserId: "someone", hostUserId: "someone"});
  api.organizer.mockClear();
  act(() => result.current.makePublic(fields));
  expect(api.organizer).not.toHaveBeenCalled();
});

it("opens website booking for a published event, and points to payments when they aren't connected", async () => {
  const paid = {admissionTerms: {capacityLimit: 30, priceInPaise: 50000, currency: "INR", cancellationPolicyId: "standard"}};
  const result = await openDraft(setup(4, {publicationState: "published"}, paid));
  expect(result.current.booking).toBeNull();
  await send("event/event-one", {publicRegistrationEnabled: false, publicRegistrationMode: "closed", publicRegistrationRevision: 2});
  api.booking.mockRejectedValueOnce(refused("failed-precondition", "organizerPaymentsNotReady"));
  act(() => result.current.openBooking());
  await waitFor(() => expect(result.current.bookingFailed).toBe("payments"));
  expect(api.booking.mock.calls[0][0]).toMatchObject({mode: "paid", expectedRegistrationRevision: 2});
  await send("event/event-one", {publicRegistrationEnabled: true, publicRegistrationMode: "paid", publicRegistrationRevision: 3});
  expect(result.current.booking).toEqual({open: true});
});
