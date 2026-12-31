import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {useState} from "react";
import {MemoryRouter} from "react-router";
import {afterEach, expect, it, vi} from "vitest";
import type {PublicFormAnswer, PublicFormQuestion} from "../model/publicFormModel";

const usePublicFormController = vi.hoisted(() => vi.fn());
vi.mock("../controllers/usePublicFormController", () => ({usePublicFormController}));
import {PublicFormPage} from "./PublicFormPage";

afterEach(cleanup);

const college = (names: string[], allowsOther = true) => ({
  questionId: "college", label: "College", kind: "singleChoice", required: true,
  options: names.map((value) => ({optionId: `id-${value}`, value, label: value})),
  canonicalFieldId: null, privacyClass: "organizerCustom", allowsOther, validation: {},
} as unknown as PublicFormQuestion);

/** The page over a controller that keeps the one answer. */
function show(question: PublicFormQuestion, first?: PublicFormAnswer) {
  const answers: PublicFormAnswer[] = [];
  const section = {sectionId: "about", title: "About you", questions: [question]};
  usePublicFormController.mockImplementation(() => {
    const [answer, setAnswer] = useState(first);
    return {
      stage: "form", form: {organizer: {name: "Juniper Labs"}, definition: {
        title: "Hack night", appearance: {preset: "editorial"}, sections: [section],
        consent: {retentionCopy: "Kept for this event", consentCopy: "Share answers"},
      }}, activeSection: section, visibleSections: [section], sectionIndex: 0,
      answers: {college: answer}, errors: {}, uploads: {},
      updateAnswer: (_id: string, value: PublicFormAnswer) => {
        answers.push(value);
        setAnswer(value);
      },
      blurQuestion: vi.fn(), consentAccepted: false,
      groupingChoices: {optedOut: false, allowedQuestionIds: []}, status: {message: "", tone: ""},
    };
  });
  render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
  return answers;
}

it("opens a field for Other and saves what the guest types", () => {
  const answers = show(college(["North", "South"]));
  expect(screen.queryByLabelText("Your answer")).toBeNull();
  fireEvent.click(screen.getByText("Other"));
  fireEvent.change(screen.getByLabelText("Your answer"), {target: {value: "Lakeside"}});
  // An answer that matches an option half-way keeps the field open.
  fireEvent.change(screen.getByLabelText("Your answer"), {target: {value: "North"}});
  expect((screen.getByLabelText("Your answer") as HTMLInputElement).value).toBe("North");
  fireEvent.click(screen.getByText("South"));
  expect(screen.queryByLabelText("Your answer")).toBeNull();
  expect(answers).toEqual(["", "Lakeside", "North", "South"]);
});

it("offers Other at the end of a long menu", () => {
  const answers = show(college(["A", "B", "C", "D", "E"]));
  const menu = screen.getByRole("combobox", {name: /College/u}) as HTMLSelectElement;
  expect([...menu.options].at(-1)?.text).toBe("Other");
  fireEvent.change(menu, {target: {value: [...menu.options].at(-1)?.value}});
  fireEvent.change(screen.getByLabelText("Your answer"), {target: {value: "Lakeside"}});
  expect(answers.at(-1)).toBe("Lakeside");
});

it("shows a saved typed answer, and no Other where the form offers none", () => {
  show(college(["North", "South"]), "Lakeside");
  expect((screen.getByLabelText("Your answer") as HTMLInputElement).value).toBe("Lakeside");
  cleanup();
  show(college(["North", "South"], false));
  expect(screen.queryByText("Other")).toBeNull();
});
