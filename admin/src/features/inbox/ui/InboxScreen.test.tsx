import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeAll, describe, expect, it, vi} from "vitest";
import type {InboxItem} from "../api/inboxRepository";
import {InboxScreen, type InboxScreenModel} from "./InboxScreen";

const stuck = {itemId: "supply-saffron-table", type: "stuck", sourceKind: "supplyIntakeRequest", sourceId: "saffron-table",
  sourcePath: "supplyIntakeRequests/saffron-table", title: "Saffron Table", subtitle: "Instagram asked to sign in.",
  cameFrom: "Sales associate on WhatsApp", nominatorUid: null, city: "mumbai",
  state: {code: "needs_person", label: "Needs a person", tone: "danger"}, status: "waiting",
  waitingSince: "2026-10-30T10:00:00.000Z", doneAt: null, assigneeUid: null, snoozedUntil: null, recommendation: null,
  listingEvent: null};

function model(fillInByHand = vi.fn(async () => true)) {
  return {items: [stuck], totals: {scopes: {waiting: 1, mine: 0, snoozed: 0, working: 0},
    types: {all: 1, listing: 0, event: 0, claim: 0, enquiry: 0, access: 0, stuck: 1}},
  scope: "waiting", type: null, city: null, page: {isPending: false, isError: false},
  detail: {item: stuck, journey: [], canWork: true, canDecideClaim: false}, detailError: false,
  position: null, nextItem: null, previousItem: null, isWorking: false, isFillingIn: false,
  listingReview: null, listingReviewFailed: false, eventReview: null, eventReviewFailed: false,
  claimEvidence: null, claimEvidenceFailed: false, hostQuery: "", hostMatches: [],
  updateItem: vi.fn(), fillInByHand} as unknown as InboxScreenModel;
}

const draw = (inbox: InboxScreenModel, canFillIn: boolean) => render(<InboxScreen canFillIn={canFillIn} canSettleWalkthroughs model={inbox}
  onSelect={vi.fn()} selectedItemId={stuck.itemId} uid="uid-1" />);

describe("a stuck nomination in the inbox", () => {
  beforeAll(() => {
    HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
    HTMLDialogElement.prototype.close = function close() { this.open = false; };
  });
  afterEach(cleanup);

  it("starts again from what the owner or Sales types", async () => {
    const fillInByHand = vi.fn(async () => true);
    draw(model(fillInByHand), true);
    fireEvent.click(screen.getByRole("button", {name: "Fill in by hand"}));
    expect((screen.getByRole("textbox", {name: /Organizer name/u}) as HTMLInputElement).value).toBe("Saffron Table");
    expect((screen.getByRole("textbox", {name: /City/u}) as HTMLInputElement).value).toBe("Mumbai");
    fireEvent.change(screen.getByRole("textbox", {name: /Links/u}), {target: {value: "https://saffrontable.example\n"}});
    fireEvent.click(screen.getByRole("button", {name: "Build a new listing"}));
    expect(fillInByHand).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("checkbox", {name: "Supper clubs"}));
    fireEvent.click(screen.getByRole("button", {name: "Build a new listing"}));
    await waitFor(() => expect(fillInByHand).toHaveBeenCalledWith({name: "Saffron Table", market: "Mumbai",
      urls: ["https://saffrontable.example"], notes: null, categories: [], formats: ["supper"]}, stuck.itemId));
    await waitFor(() => expect(screen.queryByRole("button", {name: "Build a new listing"})).toBeNull());
  });

  it("holds back a link that is not a web address", () => {
    const fillInByHand = vi.fn(async () => true);
    draw(model(fillInByHand), true);
    fireEvent.click(screen.getByRole("button", {name: "Fill in by hand"}));
    fireEvent.change(screen.getByRole("textbox", {name: /Links/u}), {target: {value: "instagram.com/saffrontable"}});
    fireEvent.click(screen.getByRole("button", {name: "Build a new listing"}));
    expect(fillInByHand).not.toHaveBeenCalled();
    expect(screen.getByText(/Links start with https/u)).toBeTruthy();
  });

  it("leaves ops able to pick it up or dismiss it, and says who can fill it in", () => {
    draw(model(), false);
    expect(screen.queryByRole("button", {name: "Fill in by hand"})).toBeNull();
    expect(screen.getByRole("button", {name: "Pick it up"})).toBeTruthy();
    expect(screen.getByRole("button", {name: "Dismiss"})).toBeTruthy();
    expect(screen.getByText("Only the owner or Sales can fill this in by hand")).toBeTruthy();
  });
});

describe("a website lead in the inbox", () => {
  afterEach(cleanup);

  const lead = {...stuck, itemId: "enquiry-lead-loft", type: "lead", sourceKind: "salesInboundIntent",
    sourceId: "lead-loft", sourcePath: "salesInboundIntents/lead-loft", title: "List a space: The Loft",
    subtitle: "WhatsApp +91 98123 45678 · 60 standing", cameFrom: "Website /venues/",
    state: {code: "reply_on_whatsapp", label: "Reply on WhatsApp", tone: "warning"}};

  it("closes only with what staff replied on WhatsApp", () => {
    const inbox = {...model(), items: [lead], detail: {item: lead, journey: [], canWork: true, canDecideClaim: false}} as
      unknown as InboxScreenModel;
    render(<InboxScreen canFillIn={false} canSettleWalkthroughs model={inbox} onSelect={vi.fn()} selectedItemId={lead.itemId} uid="uid-1" />);
    expect(screen.getByText(/Reply on WhatsApp first/u)).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Close"}));
    expect(inbox.updateItem).not.toHaveBeenCalled();
    fireEvent.change(screen.getByRole("textbox", {name: /What you replied/u}), {target: {value: "Sent the venue guide"}});
    fireEvent.click(screen.getByRole("button", {name: "Close"}));
    expect(inbox.updateItem).toHaveBeenCalledWith({itemId: lead.itemId, action: "dismiss", assigneeUid: null,
      snoozedUntil: null, note: "Sent the venue guide"}, "Closed. It stays in Done if you need it back.");
  });
});

describe("answering a lead", () => {
  afterEach(cleanup);

  const lead = {...stuck, itemId: "enquiry-guide", type: "lead", sourceKind: "salesInboundIntent", sourceId: "guide",
    title: "Send the setup guide: Kavya Rao", state: {code: "reply_on_whatsapp", label: "Reply on WhatsApp", tone: "warning"}};
  const offer = {whatsapp: {phone: "+919812345678", message: "Hi Kavya"}, intentRevision: 3, canLink: true, canFollowUp: true, canSendTemplate: true};
  const open = (item: object, given: object | null, extra: object = {}, canFillIn = true) => {
    const inbox = {...model(), items: [item], linkEnquiry: vi.fn(), createHostFromLead: vi.fn(async () => true), ...extra,
      detail: {item, journey: [], canWork: true, canDecideClaim: false, lead: given}} as unknown as InboxScreenModel;
    render(<InboxScreen canFillIn={canFillIn} canSettleWalkthroughs model={inbox} onSelect={vi.fn()} selectedItemId="enquiry-guide" uid="uid-1" />);
    return inbox;
  };
  const blank = {itemId: "enquiry-guide", assigneeUid: null, snoozedUntil: null, note: null};

  it("opens WhatsApp with the message as edited, and records the reply once", () => {
    const opened = vi.spyOn(window, "open").mockReturnValue(null);
    const inbox = open(lead, offer);
    fireEvent.change(screen.getByRole("textbox", {name: /Your message/u}), {target: {value: "Hi Kavya, one minute?"}});
    fireEvent.click(screen.getByRole("button", {name: "Reply on WhatsApp"}));
    expect(opened).toHaveBeenCalledWith("https://wa.me/919812345678?text=Hi%20Kavya%2C%20one%20minute%3F", "_blank", "noopener,noreferrer");
    expect(inbox.updateItem).toHaveBeenCalledWith({...blank, action: "reply"}, expect.stringContaining("Press send"));
    cleanup();
    const again = open({...lead, firstReply: {at: "2026-10-30T11:00:00.000Z", workingMinutes: 60, byName: "Riya Sharma"}}, offer);
    expect(screen.getByText("After 1 hr of working time, by Riya Sharma")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Write again on WhatsApp"}));
    expect(again.updateItem).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", {name: "It wasn't sent"}));
    expect(again.updateItem).toHaveBeenCalledWith({...blank, action: "undoReply"}, expect.anything());
    opened.mockRestore();
  });

  it("links the picked host at the revision that was read, with the follow-up day", () => {
    const inbox = open({...lead, followUpAt: "2026-11-05T04:30:00.000Z"}, offer, {hostQuery: "Quay",
      hostMatches: [{organizerId: "quayside", name: "Quayside Supper Club", city: "Mumbai"}]});
    fireEvent.click(screen.getByRole("button", {name: /Quayside Supper Club/u}));
    fireEvent.click(screen.getByRole("button", {name: "Link to Quayside Supper Club"}));
    expect(inbox.linkEnquiry).toHaveBeenCalledWith({intentId: "guide", organizerId: "quayside", expectedRevision: 3,
      followUpAt: "2026-11-05T04:30:00.000Z"}, "Quayside Supper Club");
  });

  it("sets a day to follow up, and starts a listing for a host we don't list", () => {
    const inbox = open(lead, offer);
    const day = new Date(Date.now() + 3 * 86_400_000).toISOString().slice(0, 10);
    fireEvent.change(screen.getByLabelText(/Follow up on/u), {target: {value: day}});
    fireEvent.click(screen.getByRole("button", {name: "Set follow-up"}));
    expect(inbox.updateItem).toHaveBeenCalledWith({...blank, action: "followUp", followUpAt: `${day}T04:30:00.000Z`}, expect.stringContaining("Sales Today"));
    fireEvent.click(screen.getByRole("button", {name: "Create host"}));
    fireEvent.change(screen.getByRole("textbox", {name: /Organizer name/u}), {target: {value: "Quayside Supper Club"}});
    fireEvent.click(screen.getByRole("checkbox", {name: "Supper clubs"}));
    fireEvent.click(screen.getByRole("button", {name: "Build a new listing"}));
    expect(inbox.createHostFromLead).toHaveBeenCalledWith(expect.objectContaining({name: "Quayside Supper Club"}), "guide");
  });

  it("leaves linking, creating and follow-ups off for Support, and linking off for a sales associate", () => {
    open(lead, {...offer, canLink: false, canFollowUp: false}, {}, false);
    expect(screen.queryByRole("textbox", {name: /Search organizers/u})).toBeNull();
    expect(screen.queryByRole("button", {name: "Create host"})).toBeNull();
    expect(screen.queryByRole("button", {name: "Set follow-up"})).toBeNull();
    expect(screen.getByRole("button", {name: "Reply on WhatsApp"})).toBeTruthy();
    cleanup();
    open(lead, {...offer, canLink: false, canSendTemplate: false});
    expect(screen.queryByRole("textbox", {name: /Search organizers/u})).toBeNull();
    expect(screen.getByRole("button", {name: "Create host"})).toBeTruthy();
    expect(screen.queryByRole("button", {name: "Send follow-up"})).toBeNull();
  });
});

describe("a host enquiry in the inbox", () => {
  afterEach(cleanup);

  const enquiry = {...stuck, itemId: "enquiry-meta-1", type: "enquiry", sourceKind: "salesInboundIntent",
    sourceId: "meta-1", sourcePath: "salesInboundIntents/meta-1", title: "Meta Test Lead",
    subtitle: "Wants to run events on Catch", cameFrom: "Host website",
    state: {code: "new", label: "New", tone: "neutral"}};

  it("closes as not a fit only with a note, and nothing is linked", () => {
    const inbox = {...model(), items: [enquiry], linkEnquiry: vi.fn(),
      detail: {item: enquiry, journey: [], canWork: true, canDecideClaim: false}} as unknown as InboxScreenModel;
    render(<InboxScreen canFillIn={false} canSettleWalkthroughs model={inbox} onSelect={vi.fn()} selectedItemId={enquiry.itemId} uid="uid-1" />);
    fireEvent.click(screen.getByRole("button", {name: "Close"}));
    expect(inbox.updateItem).not.toHaveBeenCalled();
    fireEvent.change(screen.getByRole("textbox", {name: /Note for the record/u}), {target: {value: "Meta test lead, not a host"}});
    fireEvent.click(screen.getByRole("button", {name: "Close"}));
    expect(inbox.updateItem).toHaveBeenCalledWith({itemId: enquiry.itemId, action: "dismiss", assigneeUid: null,
      snoozedUntil: null, note: "Meta test lead, not a host"}, "Closed. It stays in Done if you need it back.");
    expect(inbox.linkEnquiry).not.toHaveBeenCalled();
  });

  it("sends the WhatsApp follow-up template for the lead it is", () => {
    const sendFollowUp = vi.fn(async () => true);
    const inbox = {...model(), items: [enquiry], sendFollowUp, isSendingFollowUp: false,
      detail: {item: enquiry, journey: [], canWork: true, canDecideClaim: false}} as unknown as InboxScreenModel;
    render(<InboxScreen canFillIn={false} canSettleWalkthroughs model={inbox} onSelect={vi.fn()} selectedItemId={enquiry.itemId} uid="uid-1" />);
    expect(screen.getByText(/at most once a week to a number/u)).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Send follow-up"}));
    expect(sendFollowUp).toHaveBeenCalledWith("meta-1");
  });

  it("comes back to the inbox once closed", () => {
    const closed = {...enquiry, status: "done", state: {code: "dismissed", label: "Dismissed", tone: "neutral"}};
    const inbox = {...model(), items: [closed],
      detail: {item: closed, journey: [], canWork: false, canDecideClaim: false}} as unknown as InboxScreenModel;
    render(<InboxScreen canFillIn={false} canSettleWalkthroughs model={inbox} onSelect={vi.fn()} selectedItemId={closed.itemId} uid="uid-1" />);
    expect(screen.queryByRole("button", {name: "Close"})).toBeNull();
    expect(screen.queryByRole("button", {name: "Send follow-up"})).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Back in the inbox"}));
    expect(inbox.updateItem).toHaveBeenCalledWith({itemId: closed.itemId, action: "reopen", assigneeUid: null,
      snoozedUntil: null, note: null}, "It's back in the inbox.");
  });
});

describe("a listing Catch sourced, in review", () => {
  beforeAll(() => {
    HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
    HTMLDialogElement.prototype.close = function close() { this.open = false; };
  });
  afterEach(cleanup);

  const listing = {...stuck, itemId: "listing-lantern", type: "listing", sourceId: "nom-lantern",
    sourcePath: "supplyIntakeRequests/nom-lantern", title: "Lantern Trail Runners", city: "indore",
    state: {code: "ready", label: "Ready to review", tone: "neutral"}};
  const review = (kind: string) => ({requestId: "nom-lantern", listingWorkItemId: "item-lantern", kind,
    submittedByRole: "associate", submittedAt: "2026-11-19T08:00:00.000Z", origin: "admin_nomination",
    market: {slug: "indore", marketId: "in-mp-indore", label: "Indore", open: true}, suggestedSlug: "lantern-trail-runners",
    listing: {name: "Lantern Trail Runners", description: "Sunday runs by the lake.", categories: ["run_clubs"],
      links: [{platform: "luma", url: "https://lantern.example/runs"}], gaps: [], eventCount: 2, researchNeeded: false,
      contentHash: "a".repeat(64), pageCount: 1, fetchedPageCount: 1}, duplicateCheck: null});
  const open = (kind: string, patch: Record<string, unknown> = {}) => {
    const approveListing = vi.fn(async () => true);
    const inbox = {...model(), items: [listing], approveListing, isApproving: false,
      detail: {item: listing, journey: [], canWork: true, canDecideClaim: false},
      listingReview: {review: {...review(kind), ...patch}, canApprove: true}} as unknown as InboxScreenModel;
    render(<InboxScreen canFillIn={false} canSettleWalkthroughs model={inbox} onSelect={vi.fn()} selectedItemId={listing.itemId} uid="uid-1" />);
    return approveListing;
  };
  const formatLabels = new Set(["Run clubs", "Racket sports", "Pickleball", "Padel", "Tennis", "Badminton", "Supper clubs",
    "Quiz nights", "Yoga and fitness", "Workshops", "Book clubs", "Outdoors"]);
  // Ticks every checklist item, leaving the format choices alone.
  const checkAll = () => screen.getAllByRole<HTMLInputElement>("checkbox")
    .filter((box) => !formatLabels.has(box.closest("label")?.textContent?.trim() ?? ""))
    .forEach((box) => { if (!box.checked) fireEvent.click(box); });

  it("needs its formats and the programmatic checks, and tags the pilot cohort without Sales work", async () => {
    const approveListing = open("nomination");
    const approve = () => screen.getByRole<HTMLButtonElement>("button", {name: "Approve and publish unclaimed"});
    // The nomination's format comes pre-picked; nightlife is never offered.
    expect(screen.getByRole<HTMLInputElement>("checkbox", {name: "Run clubs"}).checked).toBe(true);
    expect(screen.queryByRole("checkbox", {name: /Nights out|Nightlife/u})).toBeNull();
    expect((screen.getByRole("textbox", {name: /Group for reports/u}) as HTMLInputElement).value).toBe("pilot-indore-1");
    for (const label of ["The city comes from their events or their own pages, not from the nomination",
      "The formats match what they run", "Nothing frames them as dating or singles",
      "No personal data: no founder names or personal phone numbers"]) {
      expect(screen.getByRole("checkbox", {name: label})).toBeTruthy();
    }
    fireEvent.change(screen.getByRole("textbox", {name: /Review note/u}), {target: {value: "Checked the Luma calendar."}});
    expect(approve().disabled).toBe(true);
    checkAll();
    expect(screen.getByRole<HTMLInputElement>("checkbox", {name: "Open Sales work for it now"}).checked).toBe(true);
    fireEvent.click(screen.getByRole("checkbox", {name: "Open Sales work for it now"}));
    fireEvent.click(screen.getByRole("checkbox", {name: "Quiz nights"}));
    fireEvent.click(approve());
    await waitFor(() => expect(approveListing).toHaveBeenCalled());
    expect(approveListing.mock.calls[0]).toMatchObject([{formats: ["runClubs", "quizNights"], cohortId: "pilot-indore-1",
      salesRecords: false, checklist: {cityEvidenceReviewed: true, formatsReviewed: true, datingFramingReviewed: true,
        personalDataReviewed: true}}, "nom-lantern"]);
  });

  it("a likely duplicate is approved only once each match is confirmed different, with a reason", async () => {
    const candidate = (organizerId: string, name: string, band: string) =>
      ({organizerId, name, score: 0.9, band, signals: [], conflicts: [], rationale: "same name"});
    const approveListing = open("self_submission", {
      listing: {...review("self_submission").listing, gaps: ["possible_duplicate_organizer"]},
      duplicateCheck: {verdict: "ambiguous", organizersCompared: 4, citySlug: "indore", truncated: false,
        candidates: [candidate("org-lake", "Lakeside Runners", "match"), candidate("org-dawn", "Dawn Patrol", "review")]}});
    const approve = () => screen.getByRole<HTMLButtonElement>("button", {name: "Approve and publish unclaimed"});
    expect(screen.queryByRole("checkbox", {name: "Dawn Patrol is a different organizer"})).toBeNull();
    fireEvent.change(screen.getByRole("textbox", {name: /Review note/u}), {target: {value: "Checked the Luma calendar."}});
    checkAll();
    expect(screen.getByRole<HTMLInputElement>("checkbox", {name: "Lakeside Runners is a different organizer"}).checked).toBe(true);
    expect(approve().disabled).toBe(true);
    fireEvent.change(screen.getByRole("textbox", {name: /Why they are different/u}),
      {target: {value: "A different lake, city and founder."}});
    expect(approve().disabled).toBe(false);
    fireEvent.click(screen.getByRole("checkbox", {name: "Lakeside Runners is a different organizer"}));
    expect(approve().disabled).toBe(true);
    fireEvent.click(screen.getByRole("checkbox", {name: "Lakeside Runners is a different organizer"}));
    fireEvent.click(approve());
    await waitFor(() => expect(approveListing).toHaveBeenCalled());
    expect(approveListing.mock.calls[0]).toMatchObject([{distinctFrom: {organizerIds: ["org-lake"],
      reason: "A different lake, city and founder."}}, "nom-lantern"]);
  });

  it("asks nothing extra of an organizer's own submission", async () => {
    const approveListing = open("self_submission");
    expect(screen.queryByRole("textbox", {name: /Group for reports/u})).toBeNull();
    expect(screen.queryByRole("checkbox", {name: "Nothing frames them as dating or singles"})).toBeNull();
    fireEvent.change(screen.getByRole("textbox", {name: /Review note/u}), {target: {value: "Checked the Luma calendar."}});
    checkAll();
    fireEvent.click(screen.getByRole("button", {name: "Approve and publish unclaimed"}));
    await waitFor(() => expect(approveListing).toHaveBeenCalled());
    const [input] = approveListing.mock.calls[0] as unknown as [Record<string, unknown>];
    expect([input.cohortId, input.salesRecords, (input.checklist as Record<string, unknown>).cityEvidenceReviewed])
      .toEqual([undefined, undefined, undefined]);
    expect(input.formats).toEqual(["runClubs"]);
  });
});

// A kind the server adds has no row here, so this stops compiling until someone says what staff do with it.
const decisions: Record<InboxItem["sourceKind"], {type: InboxItem["type"]; button: string; note?: string; calls: string}> = {
  supplyIntakeRequest: {type: "listing", button: "Review and approve", calls: "openListingReview"},
  organizerClaimRequest: {type: "claim", button: "Recommend approval", note: "Phone verified", calls: "recommendClaim"},
  salesInboundIntent: {type: "enquiry", button: "Link to Quayside Supper Club", calls: "linkEnquiry"},
  accessApplication: {type: "access", button: "Approve", note: "Fits", calls: "decideAccess"},
  externalEvent: {type: "event", button: "Review and publish", calls: "openEventReview"},
  walkthroughBooking: {type: "enquiry", button: "I confirmed it", calls: "settleWalkthrough"},
  takedownRequest: {type: "takedown", button: "Pick it up", calls: "updateItem"},
};

describe("what each kind of inbox item is decided with", () => {
  afterEach(cleanup);

  it.each(Object.entries(decisions))("%s", (sourceKind, {type, button, note, calls}) => {
    const item = {...stuck, itemId: `item-${sourceKind}`, type, sourceKind, sourceId: "source-1",
      listingEvent: {intakeRequestId: "request-1", eventWorkItemId: "work-1"}};
    const actions = Object.fromEntries(Object.values(decisions).map((row) => [row.calls, vi.fn(async () => true)]));
    const inbox = {...model(), ...actions, items: [item], hostQuery: "Quay",
      hostMatches: [{organizerId: "quayside", name: "Quayside Supper Club", city: null}],
      detail: {item, journey: [], canWork: true, canDecideClaim: false}} as unknown as InboxScreenModel;
    render(<InboxScreen canFillIn canSettleWalkthroughs model={inbox} onSelect={vi.fn()} selectedItemId={item.itemId} uid="uid-1" />);
    if (type === "enquiry" && calls === "linkEnquiry") fireEvent.click(screen.getByText("Quayside Supper Club"));
    if (note) fireEvent.change(screen.getByRole("textbox", {name: /Note/u}), {target: {value: note}});
    fireEvent.click(screen.getByRole("button", {name: button}));
    for (const [name, action] of Object.entries(actions)) expect(action, name).toHaveBeenCalledTimes(name === calls ? 1 : 0);
  });
});

describe("a booked walkthrough in the inbox", () => {
  afterEach(cleanup);

  const booking = {...stuck, itemId: `walkthrough-wt-${"a".repeat(40)}`, type: "enquiry", sourceKind: "walkthroughBooking",
    sourceId: `wt-${"a".repeat(40)}`, title: "Kavya Rao", state: {code: "confirm_on_whatsapp", label: "Confirm on WhatsApp", tone: "warning"}};
  const drawBooking = (canSettleWalkthroughs: boolean) => {
    const settleWalkthrough = vi.fn(async () => true);
    const inbox = {...model(), items: [booking], settleWalkthrough,
      detail: {item: booking, journey: [], canWork: true, canDecideClaim: false}} as unknown as InboxScreenModel;
    render(<InboxScreen canFillIn={false} canSettleWalkthroughs={canSettleWalkthroughs} model={inbox} onSelect={vi.fn()}
      selectedItemId={booking.itemId} uid="uid-1" />);
    return settleWalkthrough;
  };

  it("cancels only with a reason, and never offers to link a host", () => {
    const settle = drawBooking(true);
    expect(screen.queryByText("Which host is it?")).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Cancel it"}));
    expect(settle).not.toHaveBeenCalled();
    fireEvent.change(screen.getByRole("textbox", {name: /Note for the record/u}), {target: {value: "They asked us to"}});
    fireEvent.click(screen.getByRole("button", {name: "Cancel it"}));
    expect(settle).toHaveBeenCalledWith({bookingId: booking.sourceId, action: "cancel", note: "They asked us to"}, "Kavya Rao");
  });

  it("tells support who can confirm it, since the server refuses them", () => {
    drawBooking(false);
    expect(screen.queryByRole("button", {name: "I confirmed it"})).toBeNull();
    expect(screen.getByRole("button", {name: "Pick it up"})).toBeTruthy();
    expect(screen.getByText(/Only an admin or the owner/u)).toBeTruthy();
  });
});

describe("a lead's reply deadline", () => {
  afterEach(cleanup);

  it("shows a late reply on the item and in the count above the queue", () => {
    const lead = {...stuck, itemId: "lead-1", type: "lead", sourceKind: "salesInboundIntent", sourceId: "1",
      waitingSince: "2026-10-19T07:00:00.000Z", replyDueAt: "2026-10-20T07:00:00.000Z", assigneeUid: "uid-9", assigneeName: "Riya Sharma"};
    // One lead on this page; the server counts the other late one too.
    const inbox = {...model(), items: [lead], replies: {overdue: 2, weekCount: 4, weekMedianMinutes: 130}, detail: {item: lead, journey: [], canWork: true, canDecideClaim: false}} as
      unknown as InboxScreenModel;
    render(<InboxScreen canFillIn={false} canSettleWalkthroughs model={inbox} onSelect={vi.fn()} selectedItemId={lead.itemId} uid="uid-1" />);
    expect(screen.getByText("Reply was due")).toBeTruthy();
    expect(screen.getByText(/20 Oct.*12:30/u)).toBeTruthy();
    expect(screen.getByText(/2 replies overdue · usual reply 2 hr 10 min this week/u)).toBeTruthy();
    expect(screen.getByText("Riya Sharma")).toBeTruthy();
    expect(screen.queryByText("uid-9")).toBeNull();
  });
});

describe("an inbox that did not load", () => {
  afterEach(cleanup);

  it("says so with a way to try again, and draws no empty list", () => {
    const inbox = {...model(), items: [], totals: null, detail: null, listState: "error", retryList: vi.fn()} as unknown as InboxScreenModel;
    render(<InboxScreen canFillIn={false} canSettleWalkthroughs model={inbox} onSelect={vi.fn()} selectedItemId={null} uid="uid-1" />);
    expect(screen.getByText("The inbox could not be loaded")).toBeTruthy();
    expect(screen.queryByRole("table", {name: "Inbox"})).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(inbox.retryList).toHaveBeenCalled();
  });

  it("says an item did not open, in the server's words when it has some, without guessing why", () => {
    const inbox = {...model(), detail: null, detailError: true, detailErrorText: null, retryDetail: vi.fn()} as unknown as InboxScreenModel;
    const {rerender} = draw(inbox, false);
    expect(screen.getByText("This item could not be loaded")).toBeTruthy();
    expect(screen.queryByText(/already/u)).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(inbox.retryDetail).toHaveBeenCalled();
    rerender(<InboxScreen canFillIn={false} canSettleWalkthroughs onSelect={vi.fn()} selectedItemId={stuck.itemId} uid="uid-1"
      model={{...inbox, detailErrorText: "This inbox item was not found."}} />);
    expect(screen.getByText("This inbox item was not found.")).toBeTruthy();
  });

  it("tries the review that failed again", () => {
    const inbox = {...model(), eventReviewFailed: true, retryListingReview: vi.fn(), retryEventReview: vi.fn()} as unknown as InboxScreenModel;
    draw(inbox, false);
    expect(screen.getByText("The review could not be opened")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(inbox.retryEventReview).toHaveBeenCalled();
    expect(inbox.retryListingReview).not.toHaveBeenCalled();
  });

  it("says a failed host search failed", () => {
    const enquiry = {...stuck, itemId: "enquiry-1", type: "enquiry", sourceKind: "salesInboundIntent", sourceId: "1"};
    const inbox = {...model(), items: [enquiry], detail: {item: enquiry, journey: [], canWork: true, canDecideClaim: false},
      hostQuery: "Quayside", hostSearchFailed: true, retryHostSearch: vi.fn()} as unknown as InboxScreenModel;
    render(<InboxScreen canFillIn canSettleWalkthroughs model={inbox} onSelect={vi.fn()} selectedItemId={enquiry.itemId} uid="uid-1" />);
    expect(screen.getByText("Organizers could not be searched")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(inbox.retryHostSearch).toHaveBeenCalled();
  });
});
