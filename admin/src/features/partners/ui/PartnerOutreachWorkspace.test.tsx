import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {PartnerOutreachWorkspace} from "./PartnerOutreachWorkspace";
const state = vi.hoisted(() => ({controller: {} as Record<string, unknown>}));
vi.mock("../controllers/usePartnerOutreachController", () => ({usePartnerOutreachController: () => state.controller}));
const props = {actorUid: "partner", organizerId: "synthetic", assignmentRevision: 1,
  accessExpiresAt: "2026-12-01T00:00:00.000Z", channel: "whatsapp", isCurrentSession: () => true};
const hash = "a".repeat(64);
function draft(status = "pending_review", draftId = "draft-one") {
  return {draftId, status, reviewedAt: status === "approved" ? "2026-10-04T00:00:00.000Z" : null,
    sendAuthority: false, draft: {draftId, contentHash: hash, subject: null, text: "Synthetic reviewed wording."}};
}
beforeEach(() => {
  state.controller = {prepared: {researchStatus: "qualified",
    contacts: [{contactId: "contact", displayName: "Synthetic contact", role: "Founder"}],
    opportunities: [{opportunityId: "opportunity", stage: "ready_to_contact", motion: "Pilot"}],
    clauses: ["observation", "capability", "cta"].map((kind) => ({clauseId: kind, kind,
      text: `${kind} wording.`, revision: 1, evidence: []}))}, currentDraft: null, preparation: {isFetching: false, isError: false},
    ticket: null, busy: false, error: null, notice: null,
    generate: vi.fn(), review: vi.fn(), copy: vi.fn(), record: vi.fn(), refresh: vi.fn(), retry: vi.fn()};
});
afterEach(() => {cleanup(); vi.clearAllMocks();});
it("requires explicit current source selections before drafting and never sends automatically", () => {
  render(<PartnerOutreachWorkspace {...props} />);
  const generate = screen.getByRole("button", {name: "Make the draft"});
  expect(generate).toHaveProperty("disabled", true);
  fireEvent.change(screen.getByLabelText("Who it is for"), {target: {value: "contact"}});
  fireEvent.change(screen.getByLabelText("About"), {target: {value: "opportunity"}});
  for (const label of ["About them: observation wording.", "What we do: capability wording.", "Question or next step: cta wording."]) fireEvent.click(screen.getByLabelText(label));
  fireEvent.click(generate);
  expect(state.controller.generate).toHaveBeenCalledWith({organizerId: "synthetic", contactId: "contact",
    opportunityId: "opportunity", observationIds: ["observation"], capabilityIds: ["capability"],
    referenceIds: [], ctaIds: ["cta"], channel: "message", purpose: "first_message"});
  expect(state.controller.record).not.toHaveBeenCalled(); expect(state.controller.copy).not.toHaveBeenCalled();
});
it("requires a new composition confirmation when a new draft has the same wording hash", () => {
  state.controller.currentDraft = draft();
  const view = render(<PartnerOutreachWorkspace {...props} />);
  const review = screen.getByRole("button", {name: "It's right"});
  expect(review).toHaveProperty("disabled", true);
  fireEvent.click(screen.getByLabelText("I checked that this is true, sounds right and goes to them the way we normally talk."));
  expect(review).toHaveProperty("disabled", false);
  state.controller.currentDraft = draft("pending_review", "draft-two");
  view.rerender(<PartnerOutreachWorkspace {...props} />);
  expect(screen.getByRole("button", {name: "It's right"})).toHaveProperty("disabled", true);
  expect(state.controller.review).not.toHaveBeenCalled();
});
it("requires a separate sending attestation and records the user's UTC time", () => {
  state.controller.currentDraft = draft("approved");
  render(<PartnerOutreachWorkspace {...props} />);
  expect(state.controller.record).not.toHaveBeenCalled();
  fireEvent.change(screen.getByLabelText("When you sent it"), {target: {value: "2026-10-04T12:30"}});
  fireEvent.click(screen.getByLabelText("I sent this message word for word."));
  fireEvent.click(screen.getByRole("button", {name: "Save that I sent it"}));
  expect(state.controller.record).toHaveBeenCalledWith("whatsapp", "2026-10-04T12:30:00.000Z");
  expect(state.controller.copy).not.toHaveBeenCalled();
});
it("withdraws private wording and all outreach controls when the current preparation is withheld", () => {
  state.controller.currentDraft = draft("approved");
  const view = render(<PartnerOutreachWorkspace {...props} />);
  expect(screen.getByLabelText("Your message")).toHaveProperty("value", "Synthetic reviewed wording.");
  state.controller.prepared = null; state.controller.currentDraft = null;
  view.rerender(<PartnerOutreachWorkspace {...props} />);
  expect(screen.queryByLabelText("Your message")).toBeNull();
  expect(screen.queryByRole("button", {name: "Save that I sent it"})).toBeNull();
});

it("says preparation is being checked before it says it is unavailable", () => {
  state.controller.prepared = null; state.controller.preparation = {isFetching: true, isError: false};
  const view = render(<PartnerOutreachWorkspace {...props} />);
  expect(screen.getByLabelText("Loading what you can use")).toBeTruthy();
  state.controller.preparation = {isFetching: false, isError: true};
  view.rerender(<PartnerOutreachWorkspace {...props} />);
  expect(screen.getByText("What you can use could not be loaded")).toBeTruthy();
});
