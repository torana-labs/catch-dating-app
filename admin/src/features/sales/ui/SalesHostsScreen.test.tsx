import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {afterEach, beforeAll, expect, it, vi} from "vitest";
import type {SalesAccountDetail, SalesContact, SalesEvidence, SalesEvidenceProposal} from "../model/salesTypes";
import {SalesHostsScreen, type SalesHostsModel} from "./SalesHostsScreen";

afterEach(cleanup);

// jsdom has no modal dialog; these stand in for the browser's open state.
beforeAll(() => {
  HTMLDialogElement.prototype.showModal = function showModal(this: HTMLDialogElement) {
    this.setAttribute("open", "");
  };
  HTMLDialogElement.prototype.close = function close(this: HTMLDialogElement) {
    this.removeAttribute("open");
  };
});

const proposal = (revision = 1): SalesEvidenceProposal => ({proposalId: "p1", organizerId: "harbor", revision, status: "pending",
  createdAt: "2026-10-30T09:00:00.000Z", clientId: "assistant", reviewReason: null,
  evidence: {organizerId: "harbor", claimKey: "identity", sourceType: "public_web", sourceRef: "https://example.test",
    observedAt: "2026-10-29T09:00:00.000Z", confidence: "medium", normalizedValue: "Runs quiz nights"}});

const noop = vi.fn();

const host = (revision: number, suppressionStatus: "clear" | "held" = "clear") =>
  ({account: {organizerId: "harbor", revision, researchStatus: "qualified", suppressionStatus},
    organizerSummary: {name: "Harbor"}, activities: [], opportunities: [], tasks: []}) as unknown as SalesAccountDetail;

const model = (overrides: Partial<SalesHostsModel> = {}): SalesHostsModel => ({query: "", setQuery: noop, validSearch: true, researchStatus: null, setResearchStatus: vi.fn(), mineOnly: false, setMineOnly: vi.fn(), rows: [], hasNextPage: false,
  hasPreviousPage: false, nextPage: noop, previousPage: noop, isLoading: false, isFailed: false, isSearching: false, retry: vi.fn(), offset: 0,
  hostFailed: false, retryHost: vi.fn(), savePerson: vi.fn(), tab: "overview", setTab: noop, logActivity: vi.fn(), addNextStep: vi.fn(),
  completeNextStep: vi.fn(), saveDeal: vi.fn(), saveHost: vi.fn(), addPerson: vi.fn(), setHold: vi.fn().mockResolvedValue(true), settleDuplicate: vi.fn().mockResolvedValue(true), uid: "dev", host: host(1),
  contacts: [], contactsFailed: false, retryContacts: vi.fn(), hasMoreContacts: false, moreContacts: vi.fn(), importedRoutes: [],
  reviewContact: vi.fn().mockResolvedValue(true), evidence: [], evidenceSignals: [], evidenceLoading: false, evidenceFailed: false,
  retryEvidence: vi.fn(), hasMoreEvidence: false, moreEvidence: vi.fn(), addEvidence: vi.fn().mockResolvedValue(true), suggestions: [proposal()], suggestionsFailed: false, retrySuggestions: vi.fn(),
  privateFields: [], privateFieldsLoading: false, privateFieldsFailed: false, retryPrivateFields: vi.fn(), saveCustomValue: vi.fn().mockResolvedValue(true),
  hasMoreSuggestions: false, moreSuggestions: vi.fn(), reviewSuggestion: vi.fn().mockResolvedValue(true), canEditResearch: true, isAdminOwner: true, commercial: null, renderPartnerAccess: null, isSaving: false, ...overrides});

const screenFor = (current: SalesHostsModel) => <SalesHostsScreen model={current} selectedOrganizerId="harbor" onSelect={noop} onOpenFit={noop} onOpenFitQueue={noop} onOpenPrivacy={noop} onOpenDemo={noop} onAddHost={noop} onOpenOrganizer={noop} />;

it("reviews the version the person read, and a refreshed version clears the reason", async () => {
  const current = model();
  const {rerender} = render(screenFor(current));
  fireEvent.click(screen.getByText("Runs quiz nights"));
  const accept = () => screen.getByRole<HTMLButtonElement>("button", {name: "Accept"});
  expect(accept().disabled).toBe(true);
  fireEvent.change(screen.getByLabelText(/^Why/u), {target: {value: "Checked the page"}});
  rerender(screenFor({...current, suggestions: [proposal(2)]}));
  expect((screen.getByLabelText(/^Why/u) as HTMLTextAreaElement).value).toBe("");
  fireEvent.change(screen.getByLabelText(/^Why/u), {target: {value: "Checked again"}});
  fireEvent.click(accept());
  await waitFor(() => expect(current.reviewSuggestion).toHaveBeenCalledWith(
    expect.objectContaining({revision: 2}), "accept", "Checked again"));
});

it("a sales associate can't decide a suggestion", () => {
  render(screenFor(model({canEditResearch: false})));
  fireEvent.click(screen.getByText("Runs quiz nights"));
  expect(screen.getByText("Waiting for a reviewer.")).toBeTruthy();
  expect(screen.queryByRole("button", {name: "Accept"})).toBeNull();
});

it("a sales associate adds sourced evidence", async () => {
  const current = model({canEditResearch: false});
  render(screenFor(current));
  fireEvent.click(screen.getAllByRole("button", {name: "Add"})[0]!);
  const add = () => screen.getAllByRole<HTMLButtonElement>("button", {name: "Add evidence"}).at(-1)!;
  expect(add().disabled).toBe(true);
  fireEvent.change(screen.getByLabelText(/^Source/u), {target: {value: "A call with the founder"}});
  fireEvent.click(add());
  await waitFor(() => expect(current.addEvidence).toHaveBeenCalledWith(expect.objectContaining({
    claimKey: "identity", sourceRef: "A call with the founder", contactId: null})));
});

it("asks for what an operation claim shows before it can be saved", () => {
  render(screenFor(model()));
  fireEvent.click(screen.getAllByRole("button", {name: "Add"})[0]!);
  fireEvent.change(screen.getByLabelText(/^Source/u), {target: {value: "Their site"}});
  const add = () => screen.getAllByRole<HTMLButtonElement>("button", {name: "Add evidence"}).at(-1)!;
  expect(add().disabled).toBe(false);
  fireEvent.change(screen.getByLabelText(/^What this helps establish/u), {target: {value: "operation"}});
  expect(add().disabled).toBe(true);
  fireEvent.change(screen.getByLabelText(/^What they run/u), {target: {value: "Waitlists"}});
  expect(add().disabled).toBe(false);
});

it("says when evidence can't be loaded instead of saying there is none, and offers a retry", () => {
  const current = model({evidenceFailed: true, suggestions: []});
  render(screenFor(current));
  expect(screen.getByText("Evidence could not be loaded")).toBeTruthy();
  expect(screen.queryByText("No evidence yet")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  expect(current.retryEvidence).toHaveBeenCalled();
});

it("keeps a hold bound to what the person opened until they've seen a newer decision", async () => {
  const current = model();
  const {rerender} = render(screenFor(current));
  fireEvent.click(screen.getByRole("button", {name: "Change"}));
  fireEvent.change(screen.getByLabelText(/^Why/u), {target: {value: "Asked us to pause"}});
  rerender(screenFor({...current, host: host(2, "held")}));
  expect(screen.getByRole("alert").textContent).toContain("on hold");
  expect(screen.queryByRole("button", {name: "Save"})).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Use the latest"}));
  expect((screen.getByLabelText(/^Why/u) as HTMLTextAreaElement).value).toBe("");
  fireEvent.change(screen.getByLabelText(/^Why/u), {target: {value: "Still paused"}});
  fireEvent.click(screen.getByRole("button", {name: "Save"}));
  await waitFor(() => expect(current.setHold).toHaveBeenCalledWith(2, "held", "Still paused"));
});

it("a sales associate sees the hold but can't change it", () => {
  render(screenFor(model({canEditResearch: false})));
  expect(screen.getByText("Account hold")).toBeTruthy();
  expect(screen.queryByRole("button", {name: "Change"})).toBeNull();
});

const person = (revision = 1, contactabilityStatus: SalesContact["relationship"]["contactabilityStatus"] = "unknown"): SalesContact => ({
  contactId: "kavya", displayName: "Kavya", relationship: {revision, role: "Founder", decisionInfluence: "decision_maker", primary: true,
    contactabilityStatus, sendAuthority: false}});
const aboutKavya = {evidenceId: "e1", organizerId: "harbor", contactId: "kavya", claimKey: "identity", sourceType: "public_web",
  sourceRef: "https://example.test/about", observedAt: "2026-10-29T09:00:00.000Z", confidence: "high", normalizedValue: "Founder"} as SalesEvidence;
const peopleModel = (overrides: Partial<SalesHostsModel> = {}) => model({suggestions: [], contacts: [person()], evidence: [aboutKavya], ...overrides});
const peopleScreen = (current: SalesHostsModel, revision = 1) => <SalesHostsScreen model={{...current, host: host(revision)}} selectedOrganizerId="harbor" onSelect={noop} onOpenFit={noop} onOpenFitQueue={noop} onOpenPrivacy={noop} onOpenDemo={noop} onAddHost={noop} onOpenOrganizer={noop} />;
const save = () => screen.getByRole<HTMLButtonElement>("button", {name: "Save"});

it("a review for drafts needs evidence about that person and a reason", async () => {
  const current = peopleModel();
  render(peopleScreen(current));
  fireEvent.click(screen.getByRole("button", {name: /^Review /u}));
  fireEvent.change(screen.getByLabelText(/^Status/u), {target: {value: "draft_reviewed"}});
  fireEvent.change(screen.getByLabelText(/^Why/u), {target: {value: "Checked their site"}});
  expect(save().disabled).toBe(true);
  fireEvent.change(screen.getByLabelText(/^Evidence about them/u), {target: {value: "e1"}});
  fireEvent.click(save());
  await waitFor(() => expect(current.reviewContact).toHaveBeenCalledWith(expect.objectContaining({contactId: "kavya"}), 1,
    "draft_reviewed", "Checked their site", "e1"));
});

it("evidence about someone else doesn't count, and more can be loaded for the review", () => {
  const moreEvidence = vi.fn();
  render(peopleScreen(peopleModel({evidence: [{...aboutKavya, contactId: "someone-else"}], hasMoreEvidence: true, moreEvidence})));
  fireEvent.click(screen.getByRole("button", {name: /^Review /u}));
  fireEvent.change(screen.getByLabelText(/^Status/u), {target: {value: "draft_reviewed"}});
  expect(screen.queryByLabelText(/^Evidence about them/u)).toBeNull();
  fireEvent.click(within(document.querySelector("dialog") as HTMLElement).getByRole("button", {name: "Show more evidence"}));
  expect(moreEvidence).toHaveBeenCalled();
});

it("a change made while reviewing is seen first, and the latest clears the old decision", () => {
  const current = peopleModel();
  const {rerender} = render(peopleScreen(current));
  fireEvent.click(screen.getByRole("button", {name: /^Review /u}));
  fireEvent.change(screen.getByLabelText(/^Status/u), {target: {value: "held"}});
  fireEvent.change(screen.getByLabelText(/^Why/u), {target: {value: "Asked us to wait"}});
  rerender(peopleScreen({...current, contacts: [person(2, "suppressed")]}));
  expect(screen.getByRole("alert").textContent).toContain("don't contact");
  expect(screen.queryByRole("button", {name: "Save"})).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Use the latest"}));
  expect((screen.getByLabelText(/^Status/u) as HTMLSelectElement).value).toBe("suppressed");
  expect((screen.getByLabelText(/^Why/u) as HTMLTextAreaElement).value).toBe("");
  expect(current.reviewContact).not.toHaveBeenCalled();
});

it("a sales associate can add someone and sees their status, but can't review them", () => {
  render(peopleScreen(peopleModel({canEditResearch: false, contacts: [person(1, "held")]})));
  expect(screen.getByText("On hold")).toBeTruthy();
  expect(screen.queryByRole("button", {name: /^Review /u})).toBeNull();
  expect(screen.queryByText("Fit and outreach")).toBeNull();
});

it("a follow-up names someone reviewed for drafts; other kinds of step don't need anyone", async () => {
  const current = peopleModel({addNextStep: vi.fn().mockResolvedValue(true)});
  const {rerender} = render(peopleScreen(current));
  fireEvent.click(screen.getAllByRole("button", {name: "Add"})[1]);
  fireEvent.change(screen.getByLabelText(/^What's next/u), {target: {value: "Send terms"}});
  const add = () => within(document.querySelector("dialog") as HTMLElement).getByRole<HTMLButtonElement>("button", {name: "Add"});
  expect(screen.getByRole("alert").textContent).toContain("Nobody here is reviewed");
  expect(add().disabled).toBe(true);
  rerender(peopleScreen({...current, contacts: [person(2, "draft_reviewed")]}));
  fireEvent.change(screen.getByLabelText(/^With/u), {target: {value: "kavya"}});
  fireEvent.click(add());
  await waitFor(() => expect(current.addNextStep).toHaveBeenCalledWith(expect.objectContaining({kind: "follow_up", contactId: "kavya"})));
  fireEvent.click(screen.getAllByRole("button", {name: "Add"})[1]);
  fireEvent.change(screen.getByLabelText(/^What's next/u), {target: {value: "Read their site"}});
  fireEvent.change(screen.getByLabelText(/^Kind/u), {target: {value: "research"}});
  fireEvent.click(add());
  await waitFor(() => expect(current.addNextStep).toHaveBeenLastCalledWith(expect.not.objectContaining({contactId: expect.anything()})));
});

it("filters the list by research and whose hosts, and says when a search can't run", () => {
  const current = model({suggestions: [], validSearch: false});
  render(<SalesHostsScreen model={{...current, host: null}} selectedOrganizerId={null} onSelect={noop} onOpenFit={noop} onOpenFitQueue={noop}
    onOpenPrivacy={noop} onOpenDemo={noop} onAddHost={noop} onOpenOrganizer={noop} />);
  fireEvent.click(screen.getByRole("button", {name: /^Needs research/u}));
  expect(current.setResearchStatus).toHaveBeenCalledWith("needs_research");
  fireEvent.click(screen.getByRole("button", {name: /^Mine/u}));
  expect(current.setMineOnly).toHaveBeenCalledWith(true);
  expect(screen.getByText(/search for a word of at least 2/u)).toBeTruthy();
});

it("a sales associate has no Mine filter or reviewed fit queue", () => {
  const current = model({suggestions: [], canEditResearch: false});
  render(<SalesHostsScreen model={{...current, host: null}} selectedOrganizerId={null} onSelect={noop} onOpenFit={noop} onOpenFitQueue={null}
    onOpenPrivacy={noop} onOpenDemo={noop} onAddHost={noop} onOpenOrganizer={noop} />);
  expect(screen.queryByRole("button", {name: /^Mine/u})).toBeNull();
  expect(screen.queryByRole("button", {name: "Reviewed fit"})).toBeNull();
  expect(screen.getByRole("button", {name: "Add or nominate"})).toBeTruthy();
});

it("starts another deal when one exists, keeping its kind and owner choices", async () => {
  const saveDeal = vi.fn().mockResolvedValue(true);
  const withDeal = {...host(1), opportunities: [{opportunityId: "o1", organizerId: "harbor", motion: "expansion", stage: "contacted",
    ownerUid: "someone", nextStep: "Call", nextStepAt: "2026-11-05T13:30:00.000Z", revision: 2}]} as unknown as SalesAccountDetail;
  render(<SalesHostsScreen model={model({host: withDeal, tab: "deals", saveDeal})} selectedOrganizerId="harbor" onSelect={noop}
    onOpenOrganizer={noop} onOpenFit={noop} onOpenFitQueue={noop} onOpenPrivacy={noop} onOpenDemo={noop} onAddHost={noop} />);
  fireEvent.click(screen.getByRole("button", {name: "Move"}));
  fireEvent.click(screen.getByRole("button", {name: "Assign to me"}));
  fireEvent.click(screen.getByRole("button", {name: "Save"}));
  await waitFor(() => expect(saveDeal).toHaveBeenCalledWith(expect.objectContaining({opportunityId: "o1"}),
    expect.objectContaining({motion: "expansion", ownerUid: "dev"})));
  cleanup();
  render(<SalesHostsScreen model={model({host: withDeal, tab: "deals", saveDeal})} selectedOrganizerId="harbor" onSelect={noop}
    onOpenOrganizer={noop} onOpenFit={noop} onOpenFitQueue={noop} onOpenPrivacy={noop} onOpenDemo={noop} onAddHost={noop} />);
  expect(screen.getByRole("button", {name: "Start a deal"})).toBeTruthy();
});

it("shows Private details on the Overview for the team, and finished steps under History", () => {
  const field = {fieldId: "sales.who", label: "Who decides", type: "string" as const, recordType: "account" as const, revision: 1};
  const drawn = render(<SalesHostsScreen model={model({host: host(1), privateFields: [field]})} selectedOrganizerId="harbor" onSelect={noop}
    onOpenOrganizer={noop} onOpenFit={noop} onOpenFitQueue={noop} onOpenPrivacy={noop} onOpenDemo={noop} onAddHost={noop} />);
  expect(screen.getByText("Private details")).toBeTruthy();
  expect(screen.queryByText("All tools")).toBeNull();
  drawn.unmount();
  render(<SalesHostsScreen model={model({host: host(1), canEditResearch: false, privateFields: [field]})} selectedOrganizerId="harbor" onSelect={noop}
    onOpenOrganizer={noop} onOpenFit={noop} onOpenFitQueue={noop} onOpenPrivacy={noop} onOpenDemo={noop} onAddHost={noop} />);
  expect(screen.queryByText("Private details")).toBeNull();
  expect(screen.getByRole("tab", {name: /History/u})).toBeTruthy();
});

it("says what each host has done with us, and a verified host reads as claimed", () => {
  const rows = [
    {organizerId: "harbor", name: "Harbor", researchStatus: "qualified" as const, lifecycle: {stage: "paid_booking" as const, since: null}},
    {organizerId: "quay", name: "Quay", researchStatus: "new" as const, lifecycle: null},
  ];
  render(<SalesHostsScreen model={{...model({suggestions: [], rows}), host: null}} selectedOrganizerId={null} onSelect={noop} onOpenFit={noop}
    onOpenFitQueue={noop} onOpenPrivacy={noop} onOpenDemo={noop} onAddHost={noop} onOpenOrganizer={noop} />);
  expect(screen.getByText("Took a paid booking")).toBeTruthy();
  cleanup();
  const verified = {...host(1), organizerSummary: {name: "Harbor", claimStatus: "verified", appVisibility: "discoverable"}} as unknown as SalesAccountDetail;
  const drawn = render(screenFor(model({host: verified})));
  expect(screen.getByText("Claimed")).toBeTruthy();
  expect(screen.queryByText("Listed")).toBeNull();
  drawn.unmount();
  const facts = {...verified, organizerSummary: {...verified.organizerSummary, lifecycle: {stage: "hosted_event", since: "2026-11-20T10:00:00.000Z"}}} as unknown as SalesAccountDetail;
  render(screenFor(model({host: facts})));
  expect(screen.getByText(/^Hosted an event, 20 Nov/u)).toBeTruthy();
});

it("an email an import listed can be added as a person, with the import as its evidence", async () => {
  const route = {importRowId: "c".repeat(64), kind: "email" as const, value: "hello@example.test", sourceId: "source-a",
    importedAt: "2026-09-20T00:00:00.000Z"};
  const current = peopleModel({importedRoutes: [route], addPerson: vi.fn().mockResolvedValue(true)});
  render(peopleScreen(current));
  const section = screen.getByText("From imports").closest("section") ?? document.body;
  expect(within(section as HTMLElement).getByText("hello@example.test")).toBeTruthy();
  fireEvent.click(within(section as HTMLElement).getByRole("button", {name: "Add"}));
  expect(screen.getByLabelText<HTMLInputElement>(/^Name/u).value).toBe("Harbor");
  const email = screen.getByLabelText<HTMLInputElement>(/^Email address/u);
  expect([email.value, email.readOnly]).toEqual(["hello@example.test", true]);
  expect(screen.getByText(/recorded as this person's evidence/u)).toBeTruthy();
  const sheet = screen.getByText("Add a person").closest("dialog") as HTMLElement;
  fireEvent.click(within(sheet).getByRole("button", {name: "Add"}));
  await waitFor(() => expect(current.addPerson).toHaveBeenCalledWith({contact: {displayName: "Harbor"},
    relationship: {role: "Listed business contact", decisionInfluence: "unknown", primary: false,
      endpoints: [{kind: "email", value: "hello@example.test", verificationStatus: "unverified"}]},
    importRowId: route.importRowId}));
});

const ruleSignals = [{claimKey: "other" as const, signalId: "watch-a", holds: true}, {claimKey: "recurrence" as const, signalId: "event-seen", holds: false}];

it("offers the rules' labels for the kind of evidence, and says when one puts the host on hold", async () => {
  const current = model({evidenceSignals: ruleSignals});
  render(screenFor(current));
  fireEvent.click(screen.getAllByRole("button", {name: "Add"})[0]!);
  expect(screen.queryByLabelText(/^Outreach rule it meets/u)).toBeNull();
  fireEvent.change(screen.getByLabelText(/^What this helps establish/u), {target: {value: "other"}});
  fireEvent.change(screen.getByLabelText(/^Outreach rule it meets/u), {target: {value: "watch-a"}});
  expect(screen.getByText(/puts the host on hold/u)).toBeTruthy();
  fireEvent.change(screen.getByLabelText(/^Source/u), {target: {value: "Their site"}});
  fireEvent.click(screen.getAllByRole("button", {name: "Add evidence"}).at(-1)!);
  await waitFor(() => expect(current.addEvidence).toHaveBeenCalledWith(expect.objectContaining({claimKey: "other", signalId: "watch-a"})));
});

it("lets a reviewer label a suggestion before accepting it", async () => {
  const base = proposal();
  const suggestion = {...base, evidence: {...base.evidence, claimKey: "other" as const, signalId: "wach-a"}};
  const current = model({evidenceSignals: ruleSignals, suggestions: [suggestion]});
  render(screenFor(current));
  fireEvent.click(screen.getByText("Runs quiz nights"));
  expect(screen.getByText("Wach a")).toBeTruthy();
  fireEvent.change(screen.getByLabelText(/^Outreach rule it meets/u), {target: {value: "watch-a"}});
  fireEvent.change(screen.getByLabelText(/^Why/u), {target: {value: "Checked the page"}});
  fireEvent.click(screen.getByRole("button", {name: "Accept"}));
  await waitFor(() => expect(current.reviewSuggestion).toHaveBeenCalledWith(suggestion, "accept", "Checked the page", "watch-a"));
});

const listFor = (overrides: Partial<SalesHostsModel>) => <SalesHostsScreen model={model({host: null, ...overrides})} selectedOrganizerId={null}
  onSelect={noop} onOpenFit={noop} onOpenFitQueue={noop} onOpenPrivacy={noop} onOpenDemo={noop} onAddHost={noop} onOpenOrganizer={noop} />;
const listed = [{organizerId: "harbor", name: "Harbor", researchStatus: "qualified" as const, stage: null, nextAction: null}] as SalesHostsModel["rows"];

it("tells loading, a failed read and an empty list apart", () => {
  const retry = vi.fn();
  const drawn = render(listFor({isLoading: true}));
  expect(screen.getByRole("progressbar", {name: "Loading hosts"})).toBeTruthy();
  drawn.rerender(listFor({isFailed: true, retry}));
  expect(screen.queryByText("No hosts yet")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  expect(retry).toHaveBeenCalled();
  drawn.rerender(listFor({}));
  expect(screen.getByText("No hosts yet")).toBeTruthy();
  drawn.rerender(listFor({query: "harbour"}));
  expect(screen.getByText("No hosts match")).toBeTruthy();
});

it("says which part of a longer list is on screen, and that a search is still running", () => {
  const drawn = render(listFor({rows: listed, hasNextPage: true}));
  expect(screen.getByText("1–1, more on the next page")).toBeTruthy();
  drawn.rerender(listFor({rows: listed, offset: 25, hasPreviousPage: true}));
  expect(screen.getByText("26–26")).toBeTruthy();
  drawn.rerender(listFor({rows: listed, isSearching: true}));
  expect(screen.getByText("searching…")).toBeTruthy();
  expect(screen.getByText("Harbor")).toBeTruthy();
});

it("a host that can't be read says so instead of showing the list", () => {
  const retryHost = vi.fn();
  const drawn = render(screenFor(model({host: null, rows: listed})));
  expect(screen.getByRole("progressbar", {name: "Loading this host"})).toBeTruthy();
  drawn.rerender(screenFor(model({host: null, rows: listed, hostFailed: true, retryHost})));
  expect(screen.getByText("This host could not be loaded")).toBeTruthy();
  expect(screen.queryByText("Harbor")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  expect(retryHost).toHaveBeenCalled();
});

it("adds a person with an Instagram handle and a website", async () => {
  const current = peopleModel({contacts: [], addPerson: vi.fn().mockResolvedValue(true)});
  render(peopleScreen(current));
  const people = screen.getByText("People").closest("section") as HTMLElement;
  fireEvent.click(within(people).getByRole("button", {name: "Add"}));
  fireEvent.change(screen.getByLabelText(/^Name/u), {target: {value: "Kavya Rao"}});
  fireEvent.change(screen.getByLabelText(/^Role with the host/u), {target: {value: "Founder"}});
  fireEvent.change(screen.getByLabelText(/^Instagram handle/u), {target: {value: " @kavya.example "}});
  fireEvent.change(screen.getByLabelText(/^Website/u), {target: {value: "example.com"}});
  const sheet = screen.getByText("Add a person").closest("dialog") as HTMLElement;
  fireEvent.click(within(sheet).getByRole("button", {name: "Add"}));
  await waitFor(() => expect(current.addPerson).toHaveBeenCalledWith({contact: {displayName: "Kavya Rao"},
    relationship: {role: "Founder", decisionInfluence: "unknown", primary: false, endpoints: [
      {kind: "instagram", value: "@kavya.example", verificationStatus: "unverified"},
      {kind: "website", value: "example.com", verificationStatus: "unverified"}]}}));
});

it("editing a person keeps every other way to reach them, and leaves them alone when none changed", async () => {
  const verified = {kind: "email" as const, value: "kavya@example.test", verificationStatus: "verified" as const, evidenceId: "e1"};
  const second = {kind: "email" as const, value: "bookings@example.test", verificationStatus: "unverified" as const};
  const kavya = {contactId: "kavya", displayName: "Kavya Rao", relationship: {revision: 4, role: "Founder", decisionInfluence: "unknown", primary: true,
    contactabilityStatus: "unknown", sendAuthority: false, endpoints: [verified, second]}} as SalesContact;
  const current = peopleModel({contacts: [kavya], savePerson: vi.fn().mockResolvedValue(true)});
  render(peopleScreen(current));
  expect(screen.getByText(/kavya@example\.test · bookings@example\.test \(unverified\)/u)).toBeTruthy();
  const open = () => fireEvent.click(screen.getByRole("button", {name: "Edit Kavya Rao"}));
  open();
  expect(screen.queryByLabelText(/^Name/u)).toBeNull();
  fireEvent.change(screen.getByLabelText(/^Role with the host/u), {target: {value: "Owner"}});
  fireEvent.click(screen.getByRole("button", {name: "Save"}));
  const saved = vi.mocked(current.savePerson).mock.calls;
  await waitFor(() => expect(saved).toHaveLength(1));
  expect(saved[0]![0]).toBe(kavya);
  expect(saved[0]![1].relationship).toEqual({role: "Owner", decisionInfluence: "unknown", primary: true});
  await waitFor(() => expect(screen.queryByRole("button", {name: "Save"})).toBeNull());
  open();
  fireEvent.change(screen.getByLabelText(/^Instagram handle/u), {target: {value: "kavya.example"}});
  fireEvent.click(screen.getByRole("button", {name: "Save"}));
  await waitFor(() => expect(saved).toHaveLength(2));
  expect(saved[1]![1].relationship.endpoints).toEqual([verified, second, {kind: "instagram", value: "kavya.example", verificationStatus: "unverified"}]);
});

it("offers the import's summary until the host has its own", async () => {
  const saveHost = vi.fn().mockResolvedValue(true);
  const imported = {summary: "Runs quiz nights.", instagramHandle: null, website: null, importedAt: "2026-12-20T00:00:00.000Z"};
  const {rerender} = render(screenFor(model({saveHost, host: {...host(1), imported}})));
  expect(screen.getByText("Summary from the import")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: /^Edit/u}));
  expect((screen.getByRole("textbox", {name: /^Summary/u}) as HTMLTextAreaElement).value).toBe("Runs quiz nights.");
  fireEvent.click(screen.getByRole("button", {name: "Save"}));
  expect(saveHost.mock.calls[0]?.[1]).toMatchObject({summary: "Runs quiz nights."});
  const own = host(2);
  rerender(screenFor(model({host: {...own, account: {...own.account, summary: "Hosts walks."}, imported}})));
  expect(screen.queryByText("Summary from the import")).toBeNull();
});

it("shows a suspected duplicate and the import's score to the team, not to a sales associate", () => {
  const suspected = {...host(1), imported: {summary: null, instagramHandle: null, website: null, importedAt: "2026-12-20T09:00:00.000Z", score: {score: 82}},
    duplicate: {mayRepeat: {organizerId: "harbor-2", name: "Harbor Walks", revision: 1}, mergedInto: null, merged: []}} as SalesAccountDetail;
  const {rerender} = render(screenFor(model({host: suspected})));
  expect(screen.getByText("Same organizer?")).toBeTruthy();
  expect(screen.getByText("Score from the import")).toBeTruthy();
  expect(screen.getByText("82")).toBeTruthy();
  rerender(screenFor(model({host: suspected, canEditResearch: false})));
  expect(screen.queryByText("Same organizer?")).toBeNull();
  expect(screen.queryByText("Merge into another host")).toBeNull();
});

const sectionCount = (title: string) => screen.getByText(title).closest("section")!.querySelector("h2, h3")?.textContent;

it("says people could not be loaded wherever one is chosen, never that nobody is there", () => {
  const current = model({contactsFailed: true});
  render(screenFor(current));
  expect(screen.getByText("People could not be loaded")).toBeTruthy();
  expect(sectionCount("People could not be loaded")).not.toMatch(/0/u);
  // Add, on Evidence then on Next steps.
  fireEvent.click(screen.getAllByRole("button", {name: "Add"})[1]!);
  expect(screen.getByText("People could not be loaded.")).toBeTruthy();
  expect(screen.queryByText(/Nobody (?:yet|here)/u)).toBeNull();
  fireEvent.click(screen.getAllByRole("button", {name: "Try again"}).at(-1)!);
  expect(current.retryContacts).toHaveBeenCalled();
  cleanup();
  render(screenFor(model({contactsFailed: true})));
  fireEvent.click(screen.getAllByRole("button", {name: "Add"})[0]!);
  expect(screen.getByText("People could not be loaded.")).toBeTruthy();
});

it("says people are loading, not that nobody is there", () => {
  render(screenFor(model({contactsLoading: true})));
  expect(screen.getByLabelText("Loading people")).toBeTruthy();
  expect(screen.queryByText("Nobody yet")).toBeNull();
});

it("says evidence and the outreach rules that come with it could not be loaded", () => {
  const person = {contactId: "c1", displayName: "Asha Menon", relationship: {revision: 1, role: "Founder", decisionInfluence: "unknown",
    primary: false, contactabilityStatus: "draft_reviewed", endpoints: []}} as unknown as SalesContact;
  const failed = {contacts: [person], evidenceFailed: true};
  render(screenFor(model(failed)));
  expect(sectionCount("Evidence could not be loaded")).not.toMatch(/0/u);
  fireEvent.click(screen.getByRole("button", {name: /^Review /u}));
  expect(screen.getByText("Evidence could not be loaded.")).toBeTruthy();
  expect(screen.queryByText(/^Add evidence about them/u)).toBeNull();
  cleanup();
  render(screenFor(model(failed)));
  fireEvent.click(screen.getAllByRole("button", {name: "Add"})[0]!);
  expect(screen.getByText("Outreach rules could not be loaded.")).toBeTruthy();
  cleanup();
  render(screenFor(model(failed)));
  fireEvent.click(screen.getByText("Runs quiz nights"));
  expect(screen.getByText("Outreach rules could not be loaded.")).toBeTruthy();
});

it("doesn't count 0 suggestions when they could not be loaded", () => {
  render(screenFor(model({suggestions: [], suggestionsFailed: true})));
  expect(screen.getByText("Suggestions could not be loaded")).toBeTruthy();
  expect(sectionCount("Suggestions could not be loaded")).not.toMatch(/0/u);
});
