import {brand} from "@catch/brand";
import {act, cleanup, fireEvent, render, screen, waitFor} from
  "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";
import type {ApprovedClause, DraftFacts, DraftSourceRequest} from
  "../model/salesIntelligenceTypes";
import type {SalesContact, SalesOpportunity} from "../model/salesTypes";
import {salesOutreachCompositionReview} from
  "./SalesOutreachCompositionReview";

const evaluatedAt = "2026-10-06T10:00:00.000Z";

function contact(contactId: string, displayName: string): SalesContact {
  return {contactId, displayName, relationship: {revision: 1,
    role: "Founder", decisionInfluence: "decision_maker", primary: true,
    contactabilityStatus: "draft_reviewed", sendAuthority: false}};
}

function opportunity(opportunityId: string, motion: string): SalesOpportunity {
  return {opportunityId, organizerId: "org-one", motion,
    stage: "ready_to_contact", ownerUid: "staff-one", nextStep: null,
    nextStepAt: null, revision: 1};
}

function clause(clauseId: string, kind: ApprovedClause["kind"],
  permission: ApprovedClause["permission"] = kind === "reference" ?
    "private_mention" : "not_required", validUntil = "2026-12-01T00:00:00.000Z"):
  ApprovedClause {
  return {clauseId, organizerId: "org-one", revision: 1, kind,
    text: `${kind} wording ${clauseId}`, state: "approved", evidenceIds: [],
    validUntil, permission, reviewedAt: evaluatedAt};
}

function baseProps() {
  return {organizerId: "org-one", evaluatedAt, eligible: true,
    blocked: false,
    contacts: [contact("contact-one", "First Contact"),
      contact("contact-two", "Second Contact")],
    opportunities: [opportunity("opportunity-one", "first_pilot"),
      opportunity("opportunity-two", "follow_up")],
    clauses: [clause("observation-one", "observation"),
      clause("capability-one", "capability"),
      clause("reference-one", "reference"), clause("cta-one", "cta")],
    nextContactCursor: null, hasPreviousContacts: false,
    onNextContacts: vi.fn(), onPreviousContacts: vi.fn(),
    onCheckFacts: vi.fn<(request: DraftSourceRequest) => Promise<DraftFacts>>(),
    onGenerate: vi.fn(async (_request: DraftSourceRequest) =>
      ({status: "completed"}))};
}

function chooseRequired({reference = false}: {reference?: boolean} = {}) {
  fireEvent.change(screen.getByLabelText("Reviewed contact"),
    {target: {value: "contact-one"}});
  fireEvent.change(screen.getByLabelText("Opportunity ready for contact"),
    {target: {value: "opportunity-one"}});
  fireEvent.change(screen.getByLabelText("Host observation"),
    {target: {value: "observation-one"}});
  fireEvent.change(screen.getByLabelText(`${brand.name} capability`),
    {target: {value: "capability-one"}});
  if (reference) fireEvent.change(screen.getByLabelText("Private reference (optional)"),
    {target: {value: "reference-one"}});
  fireEvent.change(screen.getByLabelText("Question or next step"),
    {target: {value: "cta-one"}});
}

afterEach(() => {cleanup(); vi.clearAllMocks();});

it("edits every composition selection and submits the exact existing request", async () => {
  const props = baseProps();
  render(salesOutreachCompositionReview(props));
  expect(screen.getByText(/not the final draft, cannot send a message/iu)).toBeTruthy();
  expect(screen.queryByRole("button", {name: /send/iu})).toBeNull();
  chooseRequired({reference: true});
  fireEvent.change(screen.getByLabelText("Reviewed contact"),
    {target: {value: "contact-two"}});
  fireEvent.change(screen.getByLabelText("Opportunity ready for contact"),
    {target: {value: "opportunity-two"}});
  fireEvent.change(screen.getByLabelText("Draft channel"),
    {target: {value: "message"}});
  expect(screen.getByText("Second Contact")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Review plan and prepare private draft"}));
  await waitFor(() => expect(props.onGenerate).toHaveBeenCalledOnce());
  expect(vi.mocked(props.onGenerate).mock.calls[0][0]).toEqual({
    organizerId: "org-one", contactId: "contact-two",
    opportunityId: "opportunity-two", observationIds: ["observation-one"],
    capabilityIds: ["capability-one"], referenceIds: ["reference-one"],
    ctaIds: ["cta-one"], channel: "message", purpose: "first_message",
  });
  expect(await screen.findByText(/review the exact server draft below/iu)).toBeTruthy();
});

it("keeps an incomplete composition plan disabled", () => {
  const props = baseProps();
  render(salesOutreachCompositionReview(props));
  fireEvent.change(screen.getByLabelText("Reviewed contact"),
    {target: {value: "contact-one"}});
  expect(screen.getByRole("button", {name: "Review plan and prepare private draft"}))
    .toHaveProperty("disabled", true);
  fireEvent.click(screen.getByRole("button", {name: "Review plan and prepare private draft"}));
  expect(props.onGenerate).not.toHaveBeenCalled();
  expect(screen.getByText("Complete every required selection")).toBeTruthy();
});

it("blocks suppressed or otherwise ineligible Sales records", () => {
  const props = {...baseProps(), eligible: false};
  render(salesOutreachCompositionReview(props));
  chooseRequired();
  expect(screen.getByRole("alert").textContent).toContain("clear contact restrictions");
  expect(screen.getByRole("button", {name: "Review plan and prepare private draft"}))
    .toHaveProperty("disabled", true);
  expect(props.onGenerate).not.toHaveBeenCalled();
});

it("excludes expired wording and references without private-mention permission", () => {
  const props = baseProps();
  props.clauses.push(
    clause("expired-observation", "observation", "not_required",
      "2026-10-01T00:00:00.000Z"),
    clause("withheld-reference", "reference", "not_required"),
  );
  render(salesOutreachCompositionReview(props));
  expect(screen.queryByRole("option", {name: /expired-observation/u})).toBeNull();
  expect(screen.queryByRole("option", {name: /withheld-reference/u})).toBeNull();
  expect(screen.getByRole("option", {name: /reference-one/u})).toBeTruthy();
});

it("submits one frozen plan while a repeated action is pending", async () => {
  let resolve!: (value: {status: string}) => void;
  const props = {...baseProps(), onGenerate: vi.fn(() =>
    new Promise<{status: string}>((done) => {resolve = done;}))};
  render(salesOutreachCompositionReview(props));
  chooseRequired();
  const button = screen.getByRole("button", {name: "Review plan and prepare private draft"});
  fireEvent.click(button);
  fireEvent.click(button);
  expect(props.onGenerate).toHaveBeenCalledOnce();
  expect(screen.getByRole("button", {name: "Submitting composition plan"}))
    .toHaveProperty("disabled", true);
  await act(async () => {resolve({status: "completed"});});
  expect(screen.getByRole("button", {name: "Review plan and prepare private draft"}))
    .toHaveProperty("disabled", true);
});

it("does not surface a prior account completion after the composition unmounts", async () => {
  let resolve!: (value: {status: string}) => void;
  const first = {...baseProps(), onGenerate: vi.fn(() =>
    new Promise<{status: string}>((done) => {resolve = done;}))};
  const view = render(salesOutreachCompositionReview(first));
  chooseRequired();
  fireEvent.click(screen.getByRole("button", {name: "Review plan and prepare private draft"}));
  const second = {...baseProps(), organizerId: "org-two",
    contacts: [contact("contact-one", "New Account Contact")],
    opportunities: [{...opportunity("opportunity-one", "new_account"),
      organizerId: "org-two"}]};
  view.rerender(salesOutreachCompositionReview(second));
  await act(async () => {resolve({status: "completed"});});
  expect(screen.queryByText(/Composition plan submitted/iu)).toBeNull();
  expect(screen.getByLabelText("Reviewed contact")).toHaveProperty("value", "");
  expect(second.onGenerate).not.toHaveBeenCalled();
});

it("reports an unconfirmed result through the existing unchanged-request recovery", async () => {
  const props = {...baseProps(), onGenerate: vi.fn(async () => null)};
  render(salesOutreachCompositionReview(props));
  chooseRequired();
  fireEvent.click(screen.getByRole("button", {name: "Review plan and prepare private draft"}));
  expect((await screen.findByRole("alert")).textContent).toContain(
    "Retry the unchanged request above");
});

function factsFor(role: string): DraftFacts {
  const row = (id: string, text: string) => ({id, text, revision: 1, organizerId: "org-one", approved: true as const,
    validUntil: "2026-12-01T00:00:00.000Z"});
  return {sourceHash: "a".repeat(64), sendAuthority: false, bundle: {schemaVersion: 1,
    organizer: {organizerId: "org-one", name: "Quayside Supper Club", revision: 1, identityStatus: "verified"},
    contact: {contactId: "contact-one", revision: 1, role, eligibility: "eligible", suppressionStatus: "clear", claimStatus: "not_required"},
    opportunity: {opportunityId: "opportunity-one", revision: 1, stage: "ready_to_contact", motion: "first_pilot"},
    language: "en", channel: "email", purpose: "first_message", evaluatedAt,
    policy: {promptVersion: "p1", playbookVersion: "b1", modelId: "none"},
    observations: [row("observation-one", "Runs two suppers a month")], capabilities: [row("capability-one", "Takes bookings")],
    references: [], ctas: [{id: "cta-one", text: "Would a call help?", revision: 1}],
    priorInteraction: null, evidenceConflictStatus: "clear"}};
}

it("shows the facts the server would write from, and prepares nothing", async () => {
  const props = baseProps();
  props.onCheckFacts.mockResolvedValue(factsFor("Founder and host"));
  render(salesOutreachCompositionReview(props));
  chooseRequired();
  fireEvent.click(screen.getByRole("button", {name: "Check the facts first"}));
  expect(await screen.findByText("Founder and host")).toBeTruthy();
  expect(screen.getByText("Runs two suppers a month")).toBeTruthy();
  expect(screen.getByText(/Host observation · good until 1 Dec/u)).toBeTruthy();
  expect(screen.getByText("Would a call help?")).toBeTruthy();
  expect(props.onCheckFacts.mock.calls[0]![0]).toMatchObject({contactId: "contact-one", observationIds: ["observation-one"], channel: "email"});
  expect(props.onGenerate).not.toHaveBeenCalled();
});

it("says why the server refuses, and clears it when a choice changes", async () => {
  const props = baseProps();
  props.onCheckFacts.mockRejectedValue(new Error("Current Sales identity or contact review blocks drafting."));
  render(salesOutreachCompositionReview(props));
  expect(screen.getByRole("button", {name: "Check the facts first"})).toHaveProperty("disabled", true);
  chooseRequired();
  fireEvent.click(screen.getByRole("button", {name: "Check the facts first"}));
  expect(await screen.findByText(/This can't be drafted yet: Current Sales identity/u)).toBeTruthy();
  fireEvent.change(screen.getByLabelText("Reviewed contact"), {target: {value: "contact-two"}});
  expect(screen.queryByText(/This can't be drafted yet/u)).toBeNull();
});

it("drops an answer that arrives after the choices changed", async () => {
  const props = baseProps();
  let answer: (facts: DraftFacts) => void = () => undefined;
  props.onCheckFacts.mockReturnValue(new Promise<DraftFacts>((resolve) => {answer = resolve;}));
  render(salesOutreachCompositionReview(props));
  chooseRequired();
  fireEvent.click(screen.getByRole("button", {name: "Check the facts first"}));
  fireEvent.change(screen.getByLabelText("Reviewed contact"), {target: {value: "contact-two"}});
  await act(async () => answer(factsFor("Founder and host")));
  expect(screen.queryByText("Founder and host")).toBeNull();
});
