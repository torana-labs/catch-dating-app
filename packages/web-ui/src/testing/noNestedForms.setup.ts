import {afterEach, beforeEach} from "vitest";
import {nestedFormsFailure, watchNestedForms} from "./nestedForms";

// Fails any test that draws a form inside another form (nestedForms.ts).
let watch: ReturnType<typeof watchNestedForms> | null = null;
beforeEach(() => {
  if (typeof document !== "undefined") watch = watchNestedForms(document);
});
afterEach(() => {
  const problems = watch?.problems() ?? [];
  watch?.stop();
  watch = null;
  if (problems.length) throw new Error(nestedFormsFailure(problems));
});
