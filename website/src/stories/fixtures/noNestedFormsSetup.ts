import {nestedFormsFailure, watchNestedForms} from "@catch/web-ui/testing";
import {afterEach, beforeEach} from "vitest";

// Fails any unit test that draws a form inside another form, whatever draws
// it (@catch/web-ui/testing). Server-side tests have no document.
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
