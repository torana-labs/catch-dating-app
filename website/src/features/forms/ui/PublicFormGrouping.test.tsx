import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {MemoryRouter} from "react-router";
import {afterEach, expect, it, vi} from "vitest";
import {publicFormsCopy} from "../../../content/forms";
import type {PublicFormQuestion} from "../model/publicFormModel";

const usePublicFormController = vi.hoisted(() => vi.fn());
vi.mock("../controllers/usePublicFormController", () => ({usePublicFormController}));
import {PublicFormPage} from "./PublicFormPage";

afterEach(cleanup);

const question = (change: Partial<PublicFormQuestion>) => ({
  questionId: "college", label: "College", kind: "singleChoice", required: true,
  options: ["North", "South"].map((value) => ({optionId: value, value, label: value})),
  canonicalFieldId: null, privacyClass: "organizerCustom", usedForGrouping: true,
  validation: {}, ...change,
} as PublicFormQuestion);
const college = question({});
const gender = question({questionId: "gender", label: "Gender",
  canonicalFieldId: "gender", privacyClass: "sensitive"});

function show(stage: "form" | "review", questions: PublicFormQuestion[]) {
  const section = {sectionId: "about", title: "About you", questions};
  const controller = {
    stage, form: {organizer: {name: "Juniper Labs"}, definition: {
      title: "Hack night", appearance: {preset: "editorial"}, sections: [section],
      consent: {retentionCopy: "Kept for this event", consentCopy: "Share answers"},
    }}, activeSection: section, visibleSections: [section], sectionIndex: 0,
    answers: {}, errors: {}, uploads: {}, updateAnswer: vi.fn(), blurQuestion: vi.fn(),
    consentAccepted: false, groupingChoices: {optedOut: false, allowedQuestionIds: []},
    updateGroupingOptOut: vi.fn(), updateGroupingAllowed: vi.fn(),
    status: {message: "", tone: ""},
  };
  usePublicFormController.mockReturnValue(controller);
  render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
  return controller;
}

it("says beside a question that its answer is used to form groups", () => {
  show("form", [college, question({questionId: "diet", label: "Diet", usedForGrouping: false})]);
  expect(screen.getAllByText("Used to form groups")).toHaveLength(1);
  expect(screen.queryByRole("checkbox", {name: publicFormsCopy.groupingAllow})).toBeNull();
});

it("asks for a separate yes, empty at first, beside an answer about the person", () => {
  const controller = show("form", [gender]);
  const box = screen.getByRole("checkbox", {name: "Use this answer to form groups"});
  expect((box as HTMLInputElement).checked).toBe(false);
  expect(screen.queryByText("Used to form groups")).toBeNull();
  fireEvent.click(box);
  expect(controller.updateGroupingAllowed).toHaveBeenCalledWith(gender, true);
});

it("offers one opt-out before submitting", () => {
  const controller = show("review", [college, gender]);
  fireEvent.click(screen.getByRole("checkbox", {name: "Don’t use my answers to form groups"}));
  expect(controller.updateGroupingOptOut).toHaveBeenCalledWith(true);
});

it("shows no opt-out when nothing is used without a separate yes", () => {
  show("review", [gender, question({questionId: "diet", usedForGrouping: false})]);
  expect(screen.queryByRole("checkbox", {name: publicFormsCopy.groupingOptOut})).toBeNull();
});
