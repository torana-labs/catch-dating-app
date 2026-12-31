import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, fireEvent, render, renderHook, screen, waitFor} from "@testing-library/react";
import type {PropsWithChildren} from "react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
const api = vi.hoisted(() => ({get: vi.fn(), set: vi.fn(), list: vi.fn(),
  listeners: new Set<(user: {uid: string} | null) => void>()}));
vi.mock("../../../shared/firebase/firebase", () => ({
  getEventAssistanceSmsPreference: api.get,
  listEventSmsPreferences: api.list,
  setEventAssistanceSmsPreference: api.set,
  watchEventRuntimeAuthState: (listener: (user: {uid: string} | null) => void) => {
    api.listeners.add(listener); listener({uid: "guest-a"});
    return () => api.listeners.delete(listener);
  },
}));
import {useEventSmsPreferenceController} from "./useEventSmsPreferenceController";
import {EventSmsPreferencePanel, EventSmsPreferenceCard} from "../ui/EventSmsPreferencePanel";
import type {SmsPreferenceView} from "../model/smsPreferenceModel";
import {newerSenderPreference} from "../model/senderPreferencePort";
import type {EventAssistanceSmsPreferenceCallableResponse as Response} from "../../../shared/contracts/generated/eventAssistanceSmsPreferenceCallableResponse";
import {eventMessagingCopy as copy} from "../../../content/eventMessaging";

const view: SmsPreferenceView = {eventId: "event", attendeeId: "attendee", senderId: "sms-current", serverTime: 1000,
  reviewHash: "a".repeat(64),
  revision: null, preference: "notSet", canEnable: true, availability: "ready",
  phoneLastFour: "9999", expiresAt: null,
  consent: {version: "catch-event-service-sms-v1", text: "Fixture event text consent."}};
const initial: Response = {outcome: "read", view};
const enabled: Response = {outcome: "applied", view: {...view, revision: 1,
  preference: "enabled", serverTime: 1001, expiresAt: 2000}};
function setup() {
  const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
  const wrapper = ({children}: PropsWithChildren) =>
    <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  return {client, wrapper};
}
function harness() {
  const context = setup();
  return {...renderHook(() => useEventSmsPreferenceController("event", "attendee"), context), ...context};
}
function deferred<T>() {
  let resolve: (value: T) => void = () => undefined;
  const promise = new Promise<T>((done) => { resolve = done; });
  return {promise, resolve};
}
function signIn(uid: string | null) {
  act(() => api.listeners.forEach((listener) => listener(uid ? {uid} : null)));
}

describe("verified event SMS controller", () => {
  beforeEach(() => {
    vi.clearAllMocks(); api.listeners.clear();
    api.list.mockImplementation(async ({eventId, attendeeId}) => ({eventId, attendeeId,
      serverTime: 1000, configuredSenderId: "sms-current", previousSenderIds: [], nextCursor: null}));
    api.get.mockResolvedValue(initial); api.set.mockResolvedValue(enabled);
  });
  afterEach(() => { cleanup(); vi.restoreAllMocks(); });

  it("locks rapid taps and ignores a stale read after confirmation", async () => {
    const h = harness();
    await waitFor(() => expect(h.result.current.state.kind).toBe("ready"));
    act(() => { h.result.current.enable(); h.result.current.enable(); });
    await waitFor(() => expect(h.result.current.state).toMatchObject({view: {preference: "enabled"}}));
    act(() => h.result.current.refresh());
    await waitFor(() => expect(api.get.mock.calls.length).toBeGreaterThan(1));
    expect(h.result.current.state).toMatchObject({view: {preference: "enabled", revision: 1}});
    expect(api.set).toHaveBeenCalledOnce();
    expect(api.set).toHaveBeenCalledWith({eventId: "event", attendeeId: "attendee", senderId: "sms-current",
      expectedRevision: null, requestId: expect.any(String),
      expectedReviewHash: view.reviewHash,
      decision: {kind: "grant", copyVersion: "catch-event-service-sms-v1"}});
    h.unmount();
  });

  it("retries the identical uncertain write and withholds another decision", async () => {
    api.set.mockRejectedValueOnce(new Error("Lost response"));
    const h = harness();
    await waitFor(() => expect(h.result.current.state.kind).toBe("ready"));
    act(() => h.result.current.enable());
    await waitFor(() => expect(h.result.current.state).toMatchObject({uncertain: true}));
    const latest = {...initial, view: {...view, serverTime: 1002,
      reviewHash: "b".repeat(64)}};
    api.get.mockResolvedValue(latest);
    act(() => h.result.current.refresh());
    expect(api.get).toHaveBeenCalledOnce();
    expect(h.result.current.state).toMatchObject({view: initial.view});
    act(() => h.result.current.disable());
    expect(api.set).toHaveBeenCalledOnce();
    act(() => h.result.current.retry());
    await waitFor(() => expect(api.set).toHaveBeenCalledTimes(2));
    expect(api.set.mock.calls[1][0]).toEqual(api.set.mock.calls[0][0]);
    expect(api.set.mock.calls[1][0].expectedReviewHash).toBe(view.reviewHash);
    await waitFor(() => expect(h.result.current.state).toMatchObject({uncertain: false}));
    h.unmount();
  });

  it("an old rendered action cannot submit a refreshed review with the same revision", async () => {
    const h = harness();
    await waitFor(() => expect(h.result.current.state.kind).toBe("ready"));
    const oldEnable = h.result.current.enable;
    const latest = {...initial, view: {...view, serverTime: 1001,
      reviewHash: "b".repeat(64)}};
    api.get.mockResolvedValue(latest);
    act(() => h.result.current.refresh());
    await waitFor(() => expect(h.result.current.state).toMatchObject({view: latest.view}));
    act(() => oldEnable());
    expect(api.set).not.toHaveBeenCalled();
    act(() => h.result.current.enable());
    await waitFor(() => expect(api.set).toHaveBeenCalledOnce());
    expect(api.set.mock.calls[0][0]).toMatchObject({expectedRevision: null,
      expectedReviewHash: latest.view.reviewHash});
    h.unmount();
  });

  it("a definite rejection can refresh instead of being stuck on the same invalid request", async () => {
    api.set.mockRejectedValueOnce(Object.assign(new Error("No longer available"),
      {code: "functions/failed-precondition"}));
    const h = harness();
    await waitFor(() => expect(h.result.current.state.kind).toBe("ready"));
    act(() => h.result.current.enable());
    await waitFor(() => expect(h.result.current.state).toMatchObject({
      pending: false, uncertain: false, notice: copy.rejected,
    }));
    act(() => h.result.current.enable());
    await waitFor(() => expect(api.set).toHaveBeenCalledTimes(2));
    expect(api.set.mock.calls[1][0].requestId).not.toBe(api.set.mock.calls[0][0].requestId);
    h.unmount();
  });

  it("fences delayed replies and old handlers across A to B to A auth changes", async () => {
    const result = deferred<Response>(); api.set.mockReturnValueOnce(result.promise);
    const h = harness();
    await waitFor(() => expect(h.result.current.state.kind).toBe("ready"));
    const oldEnable = h.result.current.enable;
    act(() => oldEnable());
    await waitFor(() => expect(api.set).toHaveBeenCalledOnce());
    signIn("guest-b"); signIn("guest-a");
    await waitFor(() => expect(h.result.current.state).toMatchObject({pending: false}));
    await act(async () => result.resolve(enabled));
    expect(h.result.current.state).toMatchObject({view: {preference: "notSet"}});
    act(() => oldEnable());
    expect(api.set).toHaveBeenCalledOnce();
    h.unmount();
  });

  it("unmounting prevents a late mutation from recreating private query data", async () => {
    const result = deferred<Response>(); api.set.mockReturnValueOnce(result.promise);
    const h = harness();
    await waitFor(() => expect(h.result.current.state.kind).toBe("ready"));
    act(() => h.result.current.enable());
    await waitFor(() => expect(api.set).toHaveBeenCalledOnce());
    h.unmount();
    await waitFor(() => expect(h.client.getQueryCache().getAll()).toHaveLength(0));
    await act(async () => result.resolve(enabled));
    expect(h.client.getQueryCache().getAll()).toHaveLength(0);
  });

  it.each([
    {eventId: "other", attendeeId: "attendee"},
    {eventId: "event", attendeeId: "other-attendee"},
  ])("keeps a new scope isolated from the previous pending write: %j", async (scope) => {
    const result = deferred<Response>(); api.set.mockReturnValueOnce(result.promise);
    const h = setup();
    const page = render(<EventSmsPreferencePanel eventId="event" attendeeId="attendee" />, h);
    fireEvent.click(await screen.findByRole("button", {name: copy.turnOn}));
    await waitFor(() => expect(api.set).toHaveBeenCalledOnce());
    api.get.mockResolvedValue({...initial, view: {...view, ...scope}});
    const current = deferred<Response>(); api.set.mockReturnValueOnce(current.promise);
    page.rerender(<EventSmsPreferencePanel {...scope} />);
    fireEvent.click(await screen.findByRole("button", {name: copy.turnOn}));
    await waitFor(() => expect(api.set).toHaveBeenCalledTimes(2));
    expect(api.set.mock.calls[1][0]).toMatchObject({...scope,
      senderId: "sms-current", expectedRevision: null});
    await act(async () => result.resolve(enabled));
    expect(screen.queryByRole("button", {name: copy.turnOff})).toBeNull();
    await act(async () => current.resolve({...enabled, view: {...enabled.view, ...scope}}));
    await screen.findByRole("button", {name: copy.turnOff});
    page.unmount();
  });

  it("explains configured sender unavailability and preserves withdrawal", async () => {
    api.get.mockResolvedValue({...initial, view: {...view, canEnable: false,
      availability: "senderUnavailable"}});
    const h = harness();
    await waitFor(() => expect(api.get).toHaveBeenCalled());
    await waitFor(() => expect(h.result.current.state).toMatchObject({kind: "ready", view: {canEnable: false}}));
    act(() => h.result.current.enable());
    expect(api.set).not.toHaveBeenCalled();
    h.unmount();
    const disable = vi.fn();
    render(<EventSmsPreferenceCard state={{kind: "ready", view: {...enabled.view,
      canEnable: false, availability: "senderUnavailable"}, pending: false,
      uncertain: false, notice: "", earlier: false}} navigation={{earlier: false, showEarlier: false,
        showCurrent: false, showPrevious: false, showNext: false, busy: false}}
      next={async () => undefined} previous={vi.fn()} current={vi.fn()} manageEarlier={vi.fn()} disable={disable} enable={vi.fn()}
      retry={vi.fn()} refresh={vi.fn()} />);
    fireEvent.click(screen.getByRole("button", {name: copy.turnOff}));
    expect(disable).toHaveBeenCalledOnce();
  });

  it("discovers the saved sender without inventing permission and withdraws earlier grants", async () => {
    api.list.mockResolvedValue({eventId: "event", attendeeId: "attendee", serverTime: 1000,
      configuredSenderId: "sms-current", previousSenderIds: ["sms-earlier"], nextCursor: null});
    api.get.mockImplementation(async (scope) => ({outcome: "read", view: {...view, ...scope,
      ...(scope.senderId === "sms-earlier" ? {revision: 1, preference: "enabled", expiresAt: 2000} : {})}}));
    const h = harness();
    await waitFor(() => expect(h.result.current.state).toMatchObject({view: {senderId: "sms-current"}}));
    expect(api.set).not.toHaveBeenCalled();
    expect(api.get).toHaveBeenCalledWith({eventId: "event", attendeeId: "attendee", senderId: "sms-current"});
    act(() => h.result.current.manageEarlier());
    await waitFor(() => expect(h.result.current.state).toMatchObject({earlier: true, view: {senderId: "sms-earlier"}}));
    act(() => h.result.current.enable());
    expect(api.set).not.toHaveBeenCalled();
    api.set.mockResolvedValue({outcome: "applied", view: {...enabled.view,
      senderId: "sms-earlier", revision: 2, preference: "disabled"}});
    act(() => h.result.current.disable());
    await waitFor(() => expect(h.result.current.state).toMatchObject({view: {preference: "disabled"}}));
    expect(api.set.mock.calls[0][0]).toMatchObject({senderId: "sms-earlier", decision: {kind: "revoke"}});
    h.unmount();
  });

  it("does not fall back to an invented sender when discovery is empty or fails", async () => {
    api.list.mockResolvedValue({eventId: "event", attendeeId: "attendee", serverTime: 1000,
      configuredSenderId: null, previousSenderIds: [], nextCursor: null});
    const h = harness();
    await waitFor(() => expect(h.result.current.state.kind).toBe("hidden"));
    expect(api.get).not.toHaveBeenCalled();
    api.list.mockRejectedValue(new Error("unavailable"));
    act(() => h.result.current.refresh());
    await waitFor(() => expect(h.result.current.state.kind).toBe("error"));
    expect(api.get).not.toHaveBeenCalled();
    expect(api.set).not.toHaveBeenCalled();
    h.unmount();
  });

  it("does not treat a different sender or an unconfirmed decision as a successful save", async () => {
    api.set.mockResolvedValue({...enabled, view: {...enabled.view, senderId: "foreign"}});
    const h = harness();
    await waitFor(() => expect(h.result.current.state.kind).toBe("ready"));
    act(() => h.result.current.enable());
    await waitFor(() => expect(h.result.current.state).toMatchObject({uncertain: true, view: {preference: "notSet"}}));
    api.set.mockResolvedValue({...enabled, view: {...enabled.view, preference: "disabled"}});
    act(() => h.result.current.retry());
    await waitFor(() => expect(api.set).toHaveBeenCalledTimes(2));
    await waitFor(() => expect(h.result.current.state).toMatchObject({uncertain: true, view: {preference: "notSet"}}));
    api.set.mockResolvedValue({...enabled, outcome: "replayed", view: {...enabled.view, revision: 3, preference: "disabled"}});
    act(() => h.result.current.retry());
    await waitFor(() => expect(h.result.current.state).toMatchObject({uncertain: false, view: {preference: "disabled"}}));
    expect(api.set.mock.calls[2][0]).toEqual(api.set.mock.calls[0][0]);
    h.unmount();
  });

});

describe("production SMS preference ordering within one validated scope", () => {
  const stopped: Response = {...enabled, view: {...enabled.view,
    revision: 2, preference: "disabled"}};
  const newerRead: Response = {...stopped, outcome: "read",
    view: {...stopped.view, serverTime: 1002}};
  const olderRead: Response = {...stopped, outcome: "read",
    view: {...stopped.view, serverTime: 999}};
  const tiedRead: Response = {...stopped, outcome: "read", view: {...stopped.view}};
  const earlierRevisionLaterTime: Response = {...enabled,
    view: {...enabled.view, serverTime: 1500}};
  const laterRevisionEarlierTime: Response = {...stopped,
    view: {...stopped.view, serverTime: 999}};
  const newerUnrecordedRead: Response = {...initial,
    view: {...initial.view, serverTime: 1001}};

  it.each([
    {name: "accepts the first response", previous: undefined, incoming: initial, expected: initial},
    {name: "keeps a saved revision over an unrecorded read", previous: enabled, incoming: initial, expected: enabled},
    {name: "accepts a saved revision over an unrecorded read", previous: initial, incoming: enabled, expected: enabled},
    {name: "keeps a newer revision despite a later clock", previous: stopped, incoming: earlierRevisionLaterTime, expected: stopped},
    {name: "accepts a newer revision despite an earlier clock", previous: enabled, incoming: laterRevisionEarlierTime, expected: laterRevisionEarlierTime},
    {name: "accepts a later clock at equal revision", previous: stopped, incoming: newerRead, expected: newerRead},
    {name: "rejects an earlier clock at equal revision", previous: stopped, incoming: olderRead, expected: stopped},
    {name: "accepts the incoming response on an exact tie", previous: stopped, incoming: tiedRead, expected: tiedRead},
    {name: "orders unrecorded reads by clock", previous: initial, incoming: newerUnrecordedRead, expected: newerUnrecordedRead},
    {name: "rejects an older unrecorded read", previous: newerUnrecordedRead, incoming: initial, expected: newerUnrecordedRead},
  ])("$name", ({previous, incoming, expected}) => {
    expect(newerSenderPreference(previous, incoming)).toBe(expected);
  });
});
