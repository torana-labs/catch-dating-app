import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {PropsWithChildren} from "react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {ownerViewFixture, ownerViewStoryBackends, ownerViewStoryReviews} from "../../../stories/fixtures/ownerView";
import type {OwnerViewBackends} from "../model/ownerViewBackends";
import type {OwnerRole} from "../model/ownerViewTypes";
import {ownerTabsFor, useOwnerViewController} from "./useOwnerViewController";

let queryClient: QueryClient;
const wrapper = ({children}: PropsWithChildren) => <QueryClientProvider client={queryClient}>{children}</QueryClientProvider>;

function render(options: {role?: OwnerRole; uid?: string | null; claimed?: boolean; backends?: OwnerViewBackends} = {}) {
  const backends = options.backends ?? ownerViewStoryBackends(ownerViewFixture(options.role ?? "owner"));
  return renderHook(() => useOwnerViewController({backends, claimed: options.claimed ?? true,
    initialUid: options.uid === undefined ? "owner-uid" : options.uid, organizerId: "lantern-lane-runners",
    replyName: "Lantern Lane Runners", reviews: ownerViewStoryReviews}), {wrapper});
}

describe("useOwnerViewController", () => {
  beforeEach(() => {
    queryClient = new QueryClient({defaultOptions: {queries: {retry: false}}});
  });
  afterEach(() => {
    cleanup();
    queryClient.clear();
  });

  it("gives each role only its tabs", () => {
    expect(ownerTabsFor(ownerViewFixture("owner").capabilities)).toEqual(["insights", "links", "page", "audience", "settings"]);
    expect(ownerTabsFor(ownerViewFixture("editor").capabilities)).toEqual(["insights", "links", "page", "audience", "settings"]);
    expect(ownerTabsFor(ownerViewFixture("analyst").capabilities)).toEqual(["insights", "settings"]);
  });

  it("shows nothing on a generated page and a sign-in line to the signed-out", () => {
    expect(render({claimed: false}).result.current.hidden).toBe(true);
    const signedOut = render({uid: null}).result.current;
    expect(signedOut.signedOut).toBe(true);
    expect(signedOut.hidden).toBe(false);
  });

  it("stays hidden for a signed-in visitor the server refuses", async () => {
    const backends = {...ownerViewStoryBackends(ownerViewFixture("owner")),
      watchView: vi.fn(async (_organizerId: string, _uid: string, _onValue: unknown, onError: (error: Error) => void) => {
        onError(Object.assign(new Error("no"), {code: "permission-denied"}));
        return () => undefined;
      })};
    const {result} = render({backends});
    await waitFor(() => expect(backends.watchView).toHaveBeenCalled());
    expect(result.current.hidden).toBe(true);
    expect(result.current.data).toBeNull();
  });

  it("an editor cannot edit about or settings", async () => {
    const {result} = render({role: "editor"});
    await waitFor(() => expect(result.current.data).not.toBeNull());
    expect(result.current.role).toBe("editor");
    expect(result.current.can("about")).toBe(false);
    expect(result.current.can("settings")).toBe(false);
    expect(result.current.can("photos")).toBe(true);
  });

  it("saves the edited links in one replace and moves a link", async () => {
    const view = ownerViewFixture("owner");
    const backends = {...ownerViewStoryBackends(view), manage: vi.fn(ownerViewStoryBackends(view).manage)};
    const {result} = render({backends});
    await waitFor(() => expect(result.current.data).not.toBeNull());
    act(() => result.current.links.moveDown(0));
    act(() => result.current.links.change(0, {pinned: true, label: "  Join the WhatsApp community  "}));
    expect(result.current.links.dirty).toBe(true);
    act(() => result.current.links.save());
    await waitFor(() => expect(backends.manage).toHaveBeenCalled());
    const command = backends.manage.mock.calls[0][0];
    expect(command.action).toBe("setLinks");
    if (command.action !== "setLinks") throw new Error("unexpected");
    expect(command.links.map((link) => link.id)).toEqual(["whatsapp", "night", "strava", "shop", "instagram", "youtube"]);
    expect(command.links[0]).toMatchObject({label: "Join the WhatsApp community", pinned: true});
    await waitFor(() => expect(result.current.notice).toMatchObject({panel: "links", text: "saved"}));
  });

  it("adds a note once however often it is retried, then pins and removes it", async () => {
    const view = ownerViewFixture("owner");
    const manage = vi.fn(ownerViewStoryBackends(view).manage).mockRejectedValueOnce(new Error("offline"));
    const {result} = render({backends: {...ownerViewStoryBackends(view), manage}});
    await waitFor(() => expect(result.current.data).not.toBeNull());
    act(() => result.current.notes.change("  Meet at the north gate.  "));
    act(() => result.current.notes.changePinned(true));
    act(() => result.current.notes.add());
    await waitFor(() => expect(result.current.notice).toMatchObject({what: "note", text: "failed"}));
    expect(result.current.notes.text).toBe("  Meet at the north gate.  ");
    act(() => result.current.notes.add());
    await waitFor(() => expect(result.current.notice).toMatchObject({what: "note", text: "saved"}));
    const [first, second] = manage.mock.calls.map(([command]) => command);
    expect(second).toMatchObject({action: "addNote", text: "Meet at the north gate.", pinned: true});
    expect(second.requestId).toBe(first.requestId);
    expect(result.current.notes.text).toBe("");
    act(() => result.current.notes.pin("note-coffee", true));
    await waitFor(() => expect(manage).toHaveBeenLastCalledWith(
      expect.objectContaining({action: "pinNote", noteId: "note-coffee", pinned: true})));
    act(() => result.current.notes.remove("note-lights"));
    await waitFor(() => expect(manage).toHaveBeenLastCalledWith(
      expect.objectContaining({action: "removeNote", noteId: "note-lights"})));
  });

  it("stops at the five notes a page holds", async () => {
    const view = ownerViewFixture("editor");
    const notes = Array.from({length: 5}, (_, index) => ({...view.notes[0], id: `note-${index}`}));
    const {result} = render({backends: ownerViewStoryBackends({...view, notes})});
    await waitFor(() => expect(result.current.data).not.toBeNull());
    expect(result.current.notes.full).toBe(true);
  });

  it("sends to followers without naming a channel, and shows where it went", async () => {
    const view = ownerViewFixture("owner");
    const backends = {...ownerViewStoryBackends(view), manage: vi.fn(ownerViewStoryBackends(view).manage)};
    const {result} = render({backends});
    await waitFor(() => expect(result.current.data).not.toBeNull());
    act(() => result.current.followers.change("New date on Saturday"));
    act(() => result.current.followers.send());
    await waitFor(() => expect(result.current.followers.delivery).not.toBeNull());
    const command = backends.manage.mock.calls[0][0];
    expect(command).toMatchObject({action: "sendFollowerMessage", text: "New date on Saturday"});
    expect("channels" in command).toBe(false);
    expect(result.current.followers.delivery).toMatchObject({appRecipientCount: 214, whatsapp: {queuedCount: 61}});
  });

  it("reports the follower allowance and a used-up month", async () => {
    const {result} = render({backends: ownerViewStoryBackends(ownerViewFixture("owner", {messagesUsed: 2}))});
    await waitFor(() => expect(result.current.data).not.toBeNull());
    expect(result.current.followers.usedUp).toBe(true);
  });
});
