import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {PropsWithChildren} from "react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {claimedOrganizerPage, generatedOrganizerPage, organizerPageReadAt, organizerStoryListing} from "../../../stories/fixtures/organizerPages";
import type {OrganizerPageRecord} from "../model/organizerPage";

const accountApi = vi.hoisted(() => ({watch: vi.fn(), read: vi.fn(), follow: vi.fn()}));
const trackMarketingEvent = vi.hoisted(() => vi.fn());
const trackOrganizerAnalytics = vi.hoisted(() => vi.fn());
const trackOrganizerLinkClick = vi.hoisted(() => vi.fn());
vi.mock("../../../shared/firebase/firebase", async (original) => ({...await original<object>(), watchWebsiteAccountAuthState: accountApi.watch,
  manageWebsiteAccount: accountApi.read, setWebsiteOrganizerFollow: accountApi.follow}));
vi.mock("../../../shared/analytics/analytics", () => ({trackMarketingEvent, getMarketingConsent: () => null, marketingConsentChangedEvent: "catch:marketing-consent-changed"}));
vi.mock("../model/analytics", () => ({trackOrganizerAnalytics, trackOrganizerLinkClick,
  observeOrganizerPageView: vi.fn(() => () => undefined)}));
vi.mock("../model/observeOrganizerProviders", () => ({observeOrganizerProviders: vi.fn(() => () => undefined)}));

import {useOrganizerPageController, type OrganizerPageBackends} from "./useOrganizerPageController";
import {brand} from "@catch/brand";

// One client per test, cleared after it: no account read, mutation or cache
// timer may outlive the test and render after jsdom is torn down.
let queryClient: QueryClient;
const wrapper = ({children}: PropsWithChildren) => <QueryClientProvider client={queryClient}>{children}</QueryClientProvider>;

function renderController(page: OrganizerPageRecord = claimedOrganizerPage, backends?: OrganizerPageBackends) {
  const listing = organizerStoryListing(page);
  return {listing, ...renderHook(() => useOrganizerPageController({backends, listing, page, readAt: organizerPageReadAt}), {wrapper})};
}

describe("useOrganizerPageController", () => {
  afterEach(() => {
    cleanup();
    queryClient.clear();
  });

  beforeEach(() => {
    queryClient = new QueryClient({defaultOptions: {queries: {retry: false}}});
    vi.clearAllMocks();
    accountApi.watch.mockImplementation((callback) => {callback({uid: "one", phoneNumber: "+919876543210"}); return vi.fn();});
    accountApi.read.mockResolvedValue({uid: "one", accountReady: true, following: false, displayName: "Ada", profileRevision: 1, eventAge: null});
    accountApi.follow.mockImplementation(async (_id, following) => {
      accountApi.read.mockResolvedValue({uid: "one", accountReady: true, following, displayName: "Ada", profileRevision: 1, eventAge: null});
      return {following};
    });
  });

  it("is a guest's page, worked out from the record at the read time", () => {
    const {result} = renderController();
    expect(result.current.role).toBe("guest");
    expect(result.current.view.nextUp?.label).toBe("Next up · in 2 days");
    expect(result.current.share.url).toBe(`${brand.web.origin}/organizers/lantern-lane-runners/`);
    expect(result.current.share.displayUrl).toBe(`${brand.web.domain}/organizers/lantern-lane-runners`);
  });

  it("follows a signed-in visitor through their account, and records the save", async () => {
    const {listing, result} = renderController();
    expect(result.current.follow.phone).toBeNull();
    await waitFor(() => expect(accountApi.read).toHaveBeenCalled());
    await waitFor(() => expect(result.current.follow.pending).toBe(false));
    act(() => result.current.follow.press());
    await waitFor(() => expect(result.current.follow.following).toBe(true));
    expect(accountApi.follow).toHaveBeenCalledWith(listing.id, true, "one");
    expect(trackOrganizerAnalytics).toHaveBeenCalledWith(listing, "organizerSave", "organizer_page");
    act(() => result.current.follow.press());
    await waitFor(() => expect(result.current.follow.following).toBe(false));
  });

  it("keeps the follow unchanged and says so when it fails", async () => {
    accountApi.follow.mockRejectedValueOnce(new Error("unavailable"));
    const {result} = renderController();
    await waitFor(() => expect(accountApi.read).toHaveBeenCalled());
    await waitFor(() => expect(result.current.follow.pending).toBe(false));
    act(() => result.current.follow.press());
    await waitFor(() => expect(result.current.follow.error).not.toBe(""));
    expect(result.current.follow.following).toBe(false);
  });

  it("resumes the requested follow after account completion", async () => {
    accountApi.read.mockResolvedValue({uid: "one", accountReady: false, following: false, displayName: "", profileRevision: 0, eventAge: null});
    const {result} = renderController();
    await waitFor(() => expect(accountApi.read).toHaveBeenCalled());
    await waitFor(() => expect(result.current.follow.pending).toBe(false));
    act(() => result.current.follow.press());
    expect(accountApi.follow).not.toHaveBeenCalled();
    accountApi.read.mockResolvedValue({uid: "one", accountReady: true, following: false, displayName: "Ada", profileRevision: 1, eventAge: null});
    await act(async () => {await result.current.follow.account?.refresh();});
    await waitFor(() => expect(result.current.follow.following).toBe(true));
    expect(accountApi.follow).toHaveBeenCalledTimes(1);
  });

  it("reads an existing follow on a new page mount", async () => {
    accountApi.read.mockResolvedValue({uid: "one", accountReady: true, following: true, displayName: "Ada", profileRevision: 1, eventAge: null});
    const {result} = renderController();
    await waitFor(() => expect(result.current.follow.following).toBe(true));
    expect(accountApi.follow).not.toHaveBeenCalled();
  });

  it("follows a signed-out visitor by phone, with WhatsApp only when ticked", async () => {
    accountApi.watch.mockImplementation((callback) => {callback(null); return vi.fn();});
    const challenge = {confirm: vi.fn(async () => undefined), clear: vi.fn()};
    const backends: OrganizerPageBackends = {followByPhone: {sendCode: vi.fn(async () => challenge), follow: vi.fn(async () => undefined)},
      submitReview: null};
    const {listing, result} = renderController(claimedOrganizerPage, backends);
    await waitFor(() => expect(result.current.follow.byPhone).toBe(true));
    act(() => result.current.follow.press());
    expect(result.current.follow.phone).toMatchObject({step: "phone", whatsapp: false});
    act(() => result.current.follow.phone!.sendCode());
    expect(result.current.follow.error).toBe("Enter a 10-digit mobile number");
    act(() => result.current.follow.phone!.setNumber("98765 43210"));
    act(() => result.current.follow.phone!.setWhatsapp(true));
    await act(async () => result.current.follow.phone!.sendCode());
    expect(backends.followByPhone!.sendCode).toHaveBeenCalledWith({phoneNumber: "+919876543210",
      recaptchaId: result.current.follow.phone!.recaptchaId});
    expect(result.current.follow.phone).toMatchObject({step: "code", shown: "+91 98765 43210"});
    act(() => result.current.follow.phone!.setCode("12a34"));
    act(() => result.current.follow.phone!.confirm());
    expect(result.current.follow.error).toBe("Enter the 6-digit code");
    act(() => result.current.follow.phone!.setCode("123456"));
    await act(async () => result.current.follow.phone!.confirm());
    expect(challenge.confirm).toHaveBeenCalledWith("123456");
    expect(backends.followByPhone!.follow).toHaveBeenCalledWith({organizerId: listing.id,
      requestId: expect.stringMatching(/^[A-Za-z0-9_-]+$/u), whatsappUpdates: true});
    expect(result.current.follow).toMatchObject({following: true, phone: {step: "done", whatsapp: true}});
    expect(accountApi.follow).not.toHaveBeenCalled();
  });

  it("follows again without a new code when the first follow fails after the code was right, and offers another when one expired", async () => {
    accountApi.watch.mockImplementation((callback) => {callback(null); return vi.fn();});
    const confirm = vi.fn().mockRejectedValueOnce(Object.assign(new Error("x"), {code: "auth/code-expired"})).mockResolvedValue(undefined);
    const backends: OrganizerPageBackends = {followByPhone: {sendCode: vi.fn(async () => ({confirm, clear: vi.fn()})),
      follow: vi.fn().mockRejectedValueOnce(new Error("offline")).mockResolvedValue(undefined)}, submitReview: null};
    const {result} = renderController(claimedOrganizerPage, backends);
    await waitFor(() => expect(result.current.follow.byPhone).toBe(true));
    const phone = () => result.current.follow.phone!;
    act(() => result.current.follow.press());
    act(() => phone().setNumber("98765 43210"));
    await act(async () => phone().sendCode());
    act(() => phone().setCode("000000"));
    await act(async () => phone().confirm());
    expect(result.current.follow.error).toBe("That code expired. Request a new one.");
    expect(phone()).toMatchObject({step: "code", code: "", resendIn: 0});
    await act(async () => phone().resendCode());
    expect(phone().resendIn).toBe(60);
    act(() => phone().setCode("123456"));
    await act(async () => phone().confirm());
    expect(phone().step).toBe("code");
    await act(async () => phone().confirm());
    expect(phone().step).toBe("done");
    expect(confirm).toHaveBeenCalledTimes(2);
    expect(backends.followByPhone!.follow).toHaveBeenCalledTimes(2);
  });

  it("opens the follow step for a signed-out visitor who arrives to follow, and never follows by itself", async () => {
    const backends: OrganizerPageBackends = {followByPhone: {sendCode: vi.fn(), follow: vi.fn()}, submitReview: null};
    window.location.hash = "#follow";
    try {
      const signedIn = renderController(claimedOrganizerPage, backends);
      await waitFor(() => expect(signedIn.result.current.follow.byPhone).toBe(false));
      expect(signedIn.result.current.follow.phone).toBeNull();
      signedIn.unmount();
      accountApi.watch.mockImplementation((callback) => {callback(null); return vi.fn();});
      const {result} = renderController(claimedOrganizerPage, backends);
      await waitFor(() => expect(result.current.follow.phone).toMatchObject({step: "phone", whatsapp: false}));
      // Closed by the visitor, it stays closed.
      act(() => result.current.follow.press());
      expect(result.current.follow.phone).toBeNull();
    } finally {window.location.hash = "";}
    expect(backends.followByPhone!.follow).not.toHaveBeenCalled();
    expect(accountApi.follow).not.toHaveBeenCalled();
  });

  it("opens the share card and copies the page link", async () => {
    const writeText = vi.fn(async () => undefined);
    Object.defineProperty(navigator, "clipboard", {configurable: true, value: {writeText}});
    const {listing, result} = renderController();
    act(() => result.current.share.toggle());
    expect(result.current.share.open).toBe(true);
    await act(async () => result.current.share.copy());
    expect(writeText).toHaveBeenCalledWith(`${brand.web.origin}/organizers/lantern-lane-runners/`);
    expect(result.current.share.copyState).toBe("copied");
    expect(trackMarketingEvent).toHaveBeenCalledWith("listing_share_completed", {club_id: listing.id, method: "clipboard"});
    writeText.mockRejectedValueOnce(new Error("denied"));
    await act(async () => result.current.share.copy());
    expect(result.current.share.copyState).toBe("failed");
  });

  it("offers the review form only on an unclaimed page with a past event", () => {
    const submitReview = vi.fn(async () => "published" as const);
    expect(renderController(generatedOrganizerPage, {followByPhone: null, submitReview: null}).result.current.review).toBeNull();
    expect(renderController(claimedOrganizerPage, {followByPhone: null, submitReview}).result.current.review).toBeNull();
    expect(renderController({...generatedOrganizerPage, pastMoments: []}, {followByPhone: null, submitReview}).result.current.review)
      .toBeNull();
    expect(renderController(generatedOrganizerPage, {followByPhone: null, submitReview}).result.current.review).not.toBeNull();
  });

  it("checks a review before posting it, then says it is waiting for moderation", async () => {
    const submitReview = vi.fn(async () => "pending" as const);
    const {listing, result} = renderController(generatedOrganizerPage, {followByPhone: null, submitReview});
    act(() => result.current.review!.submit());
    expect(result.current.review!.error).toBe("Choose a star rating");
    act(() => result.current.review!.setStars(5));
    act(() => result.current.review!.setText("Too short"));
    act(() => result.current.review!.submit());
    expect(result.current.review!.error).toBe("Write at least 20 characters");
    act(() => result.current.review!.setText("x".repeat(1001)));
    act(() => result.current.review!.submit());
    expect(result.current.review!.error).toBe("Keep it under 1,000 characters");
    act(() => result.current.review!.setText("A friendly crowd and a well paced loop."));
    act(() => result.current.review!.submit());
    expect(result.current.review!.error).toBe("Add your first name");
    act(() => result.current.review!.setName(" Asha "));
    await act(async () => result.current.review!.submit());
    expect(submitReview).toHaveBeenCalledWith({organizerId: listing.id, rating: 5,
      comment: "A friendly crowd and a well paced loop.", reviewerName: "Asha", submittedFromPath: generatedOrganizerPage.path});
    expect(result.current.review!.done).toBe("pending");
    expect(result.current.review!.error).toBe("");
    expect(trackMarketingEvent).toHaveBeenCalledWith("listing_public_review_submitted",
      {club_id: listing.id, anonymous: false, configured: true, moderation_status: "pending"});
  });

  it("says why the server refused a review or a follow", async () => {
    const refusal = (message: string) => Object.assign(new Error(message), {code: "functions/failed-precondition"});
    const submitReview = vi.fn(async () => {throw refusal("You have already reviewed this event.");});
    const page = renderController(generatedOrganizerPage, {followByPhone: null, submitReview}).result;
    act(() => page.current.review!.setStars(4));
    act(() => page.current.review!.setText("A friendly crowd and a well paced loop."));
    act(() => page.current.review!.setName("Asha"));
    await act(async () => page.current.review!.submit());
    expect(page.current.review!.error).toBe("You have already reviewed this event.");

    accountApi.watch.mockImplementation((callback) => {callback(null); return vi.fn();});
    const challenge = {confirm: vi.fn(async () => undefined), clear: vi.fn()};
    const {result} = renderController(claimedOrganizerPage, {submitReview: null, followByPhone: {sendCode: vi.fn(async () => challenge),
      follow: vi.fn(async () => {throw refusal("This account cannot follow organizers.");})}});
    await waitFor(() => expect(result.current.follow.byPhone).toBe(true));
    act(() => result.current.follow.press());
    act(() => result.current.follow.phone!.setNumber("98765 43210"));
    await act(async () => result.current.follow.phone!.sendCode());
    act(() => result.current.follow.phone!.setCode("123456"));
    await act(async () => result.current.follow.phone!.confirm());
    expect(result.current.follow.error).toBe("This account cannot follow organizers.");
  });

  it("sends link, event and claim clicks as organizer analytics", () => {
    const {listing, result} = renderController(generatedOrganizerPage);
    const {view} = result.current;
    result.current.openLink(view.links[1]);
    expect(trackOrganizerAnalytics).toHaveBeenLastCalledWith(listing, "contactClick", "source_socialProfile");
    result.current.openEvent(view.upcoming[0]);
    expect(trackOrganizerAnalytics).toHaveBeenLastCalledWith(listing, "outboundClick", "external_event_booking", "harbour-sun-1");
    result.current.openClaim();
    expect(trackOrganizerAnalytics).toHaveBeenLastCalledWith(listing, "claimClick", "claim_unlocks_panel");
    const claimed = renderController().result.current;
    claimed.openEvent(claimed.view.upcoming[0]);
    expect(trackOrganizerAnalytics).toHaveBeenLastCalledWith(expect.anything(), "outboundClick", "catch_event_card", "lantern-sun-1");
    const calls = trackOrganizerAnalytics.mock.calls.length;
    claimed.openLink(claimed.view.links[1]);
    expect(trackOrganizerLinkClick).toHaveBeenLastCalledWith(expect.anything(), "whatsapp", "organizer_page");
    expect(trackOrganizerAnalytics).toHaveBeenCalledTimes(calls);
  });
});
