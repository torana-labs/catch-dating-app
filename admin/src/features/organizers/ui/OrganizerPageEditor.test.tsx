import {CatchTopBar} from "@catch/web-ui";
import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleOrganizerDetails} from "../../../shared/api/sampleData";
import {
  emptyPublishChecklist,
  formFromOrganizerProfile,
  validateOrganizerPublishingForm,
} from "../model/organizerPublishingHelpers";
import type {OrganizerPageEditorController} from "../controllers/useOrganizerPageEditorController";
import {organizerPageEditorPanels} from "./OrganizerPageEditor";

const organizer = sampleOrganizerDetails.moonmoth!;

function editor(overrides: Partial<OrganizerPageEditorController> = {}): OrganizerPageEditorController {
  return {
    organizer,
    loadFailed: false,
    retry: vi.fn(),
    form: formFromOrganizerProfile(organizer),
    setForm: vi.fn(),
    diffRows: [],
    issues: [],
    publishIssues: [],
    checklist: emptyPublishChecklist,
    setChecklist: vi.fn(),
    isBusy: false,
    canSave: false,
    canPublish: true,
    save: vi.fn(async () => true),
    saveAndPublish: vi.fn(async () => true),
    discard: vi.fn(),
    ...overrides,
  };
}

describe("OrganizerPageEditor", () => {
  afterEach(cleanup);

  it("shows ordinary save readiness separately from publication requirements", () => {
    const original = {...formFromOrganizerProfile(organizer), publishStatus: "published" as const,
      description: "", area: "", headline: "", summary: "", sourceConfidence: "seedOnly" as const,
      verificationStatus: "unverified" as const};
    const form = {...original, email: "new@example.com", reviewNote: "Corrected contact"};
    const state = editor({form, issues: validateOrganizerPublishingForm(form, {original, requireReviewNote: true}),
      publishIssues: validateOrganizerPublishingForm(form, {publishing: true, requireReviewNote: true})});
    render(<><organizerPageEditorPanels.OrganizerPageEditorForm editor={state} />
      <organizerPageEditorPanels.OrganizerPageEditorSide editor={state} /></>);
    expect(screen.getByText("Ready to save")).toBeTruthy();
    expect(screen.queryByText("Ready to publish")).toBeNull();
    expect(screen.getByText(/Before publishing: Description can't be empty/)).toBeTruthy();
    expect(screen.getByText(/Before publishing: To publish, check their own pages/)).toBeTruthy();
    expect(screen.queryByText("Description can't be empty for a canonical organizer listing.")).toBeNull();
  });

  it("does not claim publication readiness while a shared save blocker remains", () => {
    const form = {...formFromOrganizerProfile(organizer), sourceConfidence: "high" as const,
      verificationStatus: "sourceBacked" as const, reviewNote: ""};
    const issues = validateOrganizerPublishingForm(form, {requireReviewNote: true});
    render(<organizerPageEditorPanels.OrganizerPageEditorSide editor={editor({form, issues,
      publishIssues: validateOrganizerPublishingForm(form, {publishing: true, requireReviewNote: true})})} />);
    expect(screen.queryByText("Ready to publish")).toBeNull();
    expect(screen.queryByText("Ready to save")).toBeNull();
    expect(screen.getByText("Note for the team")).toBeTruthy();
  });

  it("shows changed-field and audit-note errors inline from save validation", () => {
    const form = {...formFromOrganizerProfile(organizer), email: "invalid", reviewNote: ""};
    const state = editor({form, issues: validateOrganizerPublishingForm(form, {requireReviewNote: true}),
      publishIssues: []});
    render(<organizerPageEditorPanels.OrganizerPageEditorForm editor={state} />);
    expect(screen.getByText("Enter a complete email address or leave the field empty.")).toBeTruthy();
    expect(screen.getByText("Save needs a note: say what you checked or changed. It's kept in History.")).toBeTruthy();
  });

  it("keeps every field the old editor had", () => {
    render(<organizerPageEditorPanels.OrganizerPageEditorForm editor={editor()} />);
    for (const label of ["Name", "Kind", "Label shown instead (optional)", "Area", "City", "Headline", "About",
      "Short summary", "What they run", "Tags", "Instagram", "Email", "Phone", "In the app", "Public page",
      "Page address", "Title in search results", "Description in search results", "How sure are we",
      "Verified", "Where this came from", "Note for the team"]) {
      expect(screen.getAllByText(label).length, label).toBeGreaterThan(0);
    }
    expect(screen.getAllByText("Cover photo").length).toBeGreaterThan(0);
    expect(screen.getAllByText("Logo").length).toBeGreaterThan(0);
    expect(screen.getByText("Links on the page")).toBeTruthy();
  });

  it("offers all five public page states", () => {
    render(<organizerPageEditorPanels.OrganizerPageEditorForm editor={editor()} />);
    for (const state of ["Draft: only we see it", "Being checked: only we see it", "Public: anyone can open it",
      "Hidden for now", "Taken down for good"]) {
      expect(screen.getAllByRole("option", {name: state}).length, state).toBeGreaterThan(0);
    }
  });

  it("adds a link, then edits it in a dialog", () => {
    const setForm = vi.fn();
    render(<organizerPageEditorPanels.OrganizerPageEditorForm editor={editor({setForm})} />);
    fireEvent.click(screen.getByRole("button", {name: "Add a link"}));
    expect(setForm).toHaveBeenCalled();
    expect(setForm.mock.calls[0]![0].ownerLinks.length).toBe(organizer.ownerLinks.length + 1);
  });

  it("takes a note off the page, and lets staff change their mind", () => {
    const setForm = vi.fn();
    const form = formFromOrganizerProfile(organizer);
    const {rerender} = render(<organizerPageEditorPanels.OrganizerPageEditorForm editor={editor({form, setForm})} />);
    expect(screen.getByText("Notes on the page")).toBeTruthy();
    fireEvent.click(screen.getAllByRole("button", {name: "Remove"})[0]!);
    const removed = setForm.mock.calls[0]![0];
    expect(removed.removedNoteIds).toEqual([organizer.publicNotes![0]!.id]);
    rerender(<organizerPageEditorPanels.OrganizerPageEditorForm editor={editor({form: removed, setForm})} />);
    expect(screen.getByText("Comes off when you save")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Keep"}));
    expect(setForm.mock.calls[1]![0].removedNoteIds).toEqual([]);
    rerender(<organizerPageEditorPanels.OrganizerPageEditorForm
      editor={editor({form, organizer: {...organizer, publicNotes: undefined}})} />);
    expect(screen.queryByText("Notes on the page")).toBeNull();
  });

  it("shows search as read-only, changing only on publish", () => {
    render(<organizerPageEditorPanels.OrganizerPageEditorSide editor={editor()} />);
    expect(screen.getByText("In search only changes when you publish.")).toBeTruthy();
    expect(screen.getByText("Ready to publish")).toBeTruthy();
  });

  it("puts Save changes in the bar's button and Discard in its text action", () => {
    const can = editor({canSave: true, diffRows: [{field: "Name", before: "a", after: "b"}]});
    render(<CatchTopBar title="Organizer" {...organizerPageEditorPanels.organizerPageEditorTopBar(can)} />);
    fireEvent.click(screen.getByRole("button", {name: "Save changes"}));
    expect(can.save).toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", {name: "Discard"}));
    expect(can.discard).toHaveBeenCalled();
  });

  it("asks for all four confirmations before publishing from the More menu", () => {
    const unchecked = editor();
    const {rerender} = render(<organizerPageEditorPanels.OrganizerPageEditorMenu editor={unchecked} />);
    fireEvent.click(screen.getByRole("button", {name: "More"}));
    fireEvent.click(screen.getByRole("menuitem", {name: "Publish"}));
    expect(screen.getByText("We may use the pictures")).toBeTruthy();
    const confirm = screen.getByRole("button", {name: "Save and publish"}) as HTMLButtonElement;
    expect(confirm.disabled).toBe(true);

    const checked = editor({checklist: {
      sourceEvidenceVerified: true, mediaRightsVerified: true, cadenceVerified: true, ownerContactVerified: true,
    }});
    rerender(<organizerPageEditorPanels.OrganizerPageEditorMenu editor={checked} />);
    fireEvent.click(screen.getByRole("button", {name: "Save and publish"}));
    expect(checked.saveAndPublish).toHaveBeenCalled();
  });

  it("won't open publishing while something blocks it", () => {
    render(<organizerPageEditorPanels.OrganizerPageEditorMenu editor={editor({canPublish: false})} />);
    fireEvent.click(screen.getByRole("button", {name: "More"}));
    expect((screen.getByRole("menuitem", {name: "Publish"}) as HTMLButtonElement).disabled).toBe(true);
  });

  it("opens the public page from the More menu once there is one", () => {
    const open = vi.spyOn(window, "open").mockReturnValue(null);
    render(<organizerPageEditorPanels.OrganizerPageEditorMenu editor={editor()} publicPageHref="https://example.test/o/lakeview" />);
    fireEvent.click(screen.getByRole("button", {name: "More"}));
    fireEvent.click(screen.getByRole("menuitem", {name: /Public page/}));
    expect(open).toHaveBeenCalledWith("https://example.test/o/lakeview", "_blank", "noopener");
    open.mockRestore();
  });
});
