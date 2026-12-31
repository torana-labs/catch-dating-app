import {createHash} from "node:crypto";
import {importAiForm} from "../../forms/formImport/aiForm";
import type {ImportedForm} from "../../forms/formImport/importedForm";
import {materializeImportedForm, organizerFormTemplateReview,
  validateOrganizerFormDefinition} from "../../forms/organizerForms";
import {fail, id, only, record, text} from "./model";
import {BRAND} from "../../../platform/generated/brand";

/**
 * The organizer's own form as a reader saw it: the shape the Forms AI
 * reader answers in (domain/forms/formImport/aiForm.ts), so the same parser turns it
 * into native form content.
 */
export interface ReadForm {
  title: string; description: string; conditional: boolean;
  sections: Array<{title: string; questions: Array<{label: string;
    helpText: string; kind: string; required: boolean; options: string[]}>}>;
}

export type SetupPlan = {mode: "manual"; requirements: string[]} | {
  mode: "template"; requirements: string[]; templateId: string;
  templateVersion: number; templateHash: string; materializerVersion: 1;
  title: string;
} | {
  mode: "imported"; requirements: string[]; form: ReadForm;
  parserVersion: 1; materializerVersion: 1;
};

const MAX_SECTIONS = 20;
const MAX_QUESTIONS = 120;
const MAX_OPTIONS = 60;

function readText(value: unknown, max: number, label: string): string {
  if (typeof value !== "string" || value.length > max) {
    return fail("invalid-argument",
      `${label} must be text of at most ${max} characters.`);
  }
  return value;
}

/** A read form, normalized to exactly the reader's fields. */
function readForm(raw: unknown): ReadForm {
  const input = record(raw);
  only(input, ["title", "description", "conditional", "sections"]);
  if (typeof input.conditional !== "boolean" ||
      !Array.isArray(input.sections) || input.sections.length === 0 ||
      input.sections.length > MAX_SECTIONS) {
    return fail("invalid-argument",
      `A read form needs 1 to ${MAX_SECTIONS} sections and says ` +
      "whether it branches.");
  }
  let questions = 0;
  const sections = input.sections.map((rawSection) => {
    const section = record(rawSection);
    only(section, ["title", "questions"]);
    if (!Array.isArray(section.questions)) {
      return fail("invalid-argument", "Each section lists its questions.");
    }
    questions += section.questions.length;
    return {title: readText(section.title, 160, "A section title"),
      questions: section.questions.map((rawQuestion) => {
        const question = record(rawQuestion);
        only(question, ["label", "helpText", "kind", "required", "options"]);
        if (typeof question.required !== "boolean" ||
            !Array.isArray(question.options) ||
            question.options.length > MAX_OPTIONS) {
          return fail("invalid-argument",
            "Each question says if it is required and lists at most " +
            `${MAX_OPTIONS} options.`);
        }
        return {label: readText(question.label, 300, "A question"),
          helpText: readText(question.helpText, 1000, "Help text"),
          kind: readText(question.kind, 40, "A question kind"),
          required: question.required,
          options: question.options.map((option) =>
            readText(option, 200, "An option"))};
      })};
  });
  if (questions === 0 || questions > MAX_QUESTIONS) {
    return fail("invalid-argument",
      `A read form needs 1 to ${MAX_QUESTIONS} questions.`);
  }
  return {title: readText(input.title, 160, "The form title"),
    description: readText(input.description, 2000, "The form description"),
    conditional: input.conditional, sections};
}

/**
 * The native form content a read form builds, through the Forms owner's
 * own parser and validator; refused when any question would be dropped or
 * the draft would not be valid.
 */
export function importedSetupForm(form: ReadForm): ImportedForm {
  const read = importAiForm(form);
  const asked = form.sections.reduce((sum, section) =>
    sum + section.questions.length, 0);
  const built = read?.imported.sections.reduce((sum, section) =>
    sum + section.questions.length, 0) ?? 0;
  if (!read || built !== asked) {
    return fail("invalid-argument",
      "Every question needs a label and a kind native forms support.");
  }
  const definition = materializeImportedForm({content: read.imported,
    formId: "sales_demo_setup", defaultTargetKind: "organizer",
    defaultTargetId: null});
  const issue = validateOrganizerFormDefinition(definition)
    .find((item) => item.severity === "error");
  if (issue) return fail("invalid-argument", issue.message);
  return read.imported;
}

/** Free-text mappings never authorize question structure or publication. */
export function reviewedSetupPlan(raw: unknown): SetupPlan {
  if (raw === undefined) {
    return {mode: "manual", requirements: [
      `Review your requirements with the ${BRAND.name} team before creating ` +
      "a form."]};
  }
  const input = record(raw);
  only(input, input.mode === "imported" ? ["mode", "requirements", "form"] :
    ["mode", "requirements", "templateId", "title"]);
  if (!Array.isArray(input.requirements) || input.requirements.length > 12) {
    return fail("invalid-argument", "List up to twelve manual setup steps.");
  }
  const requirements = input.requirements.map(text);
  if (input.mode === "manual") {
    if (input.templateId !== undefined || input.title !== undefined ||
        requirements.length === 0) {
      return fail("invalid-argument", "Manual setup needs explicit steps.");
    }
    return {mode: "manual", requirements};
  }
  if (input.mode === "imported") {
    const form = readForm(input.form);
    importedSetupForm(form);
    return {mode: "imported", requirements, form, parserVersion: 1,
      materializerVersion: 1};
  }
  if (input.mode !== "template") {
    return fail("invalid-argument", "Choose a supported setup mode.");
  }
  const template = organizerFormTemplateReview(id(input.templateId));
  return {mode: "template", requirements, ...template,
    title: text(input.title)};
}

export function currentSetupPlan(plan: SetupPlan | undefined): SetupPlan {
  if (!plan) return reviewedSetupPlan(undefined);
  if (plan.mode === "template") {
    const current = organizerFormTemplateReview(plan.templateId);
    if (current.templateVersion !== plan.templateVersion ||
        current.templateHash !== plan.templateHash ||
        current.materializerVersion !== plan.materializerVersion) {
      return fail("failed-precondition",
        "The template changed. Ask for a newly reviewed setup plan.");
    }
  }
  if (plan.mode === "imported") {
    if (plan.parserVersion !== 1 || plan.materializerVersion !== 1) {
      return fail("failed-precondition",
        "The form reader changed. Ask for a newly reviewed setup plan.");
    }
    importedSetupForm(plan.form);
  }
  return plan;
}

export function setupPlanHash(plan: SetupPlan): string {
  return createHash("sha256").update(JSON.stringify(plan)).digest("hex");
}
