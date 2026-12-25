/*
 * No form may sit inside another in the page. Browsers stop a nested form's
 * submit event at the outer form, so React, which listens at the document,
 * never sees it: the browser submits the inner form itself and reloads the
 * page. That reload hid the walkthrough booking's sign-in for every visitor.
 * The test setups (web-ui's, the website's unit tests and its Storybook
 * preview) watch every test with this and fail one that draws a form inside a
 * form at any moment, whatever draws it.
 */

// On the global, so a test and its setup agree when the test runner loads
// this module once for each.
const expectedKey = Symbol.for("catch.nestedForms.expectedInThisTest");
const flags = globalThis as unknown as Record<symbol, boolean | undefined>;

function name(form: Element): string {
  return form.getAttribute("aria-label") ?? form.getAttribute("name") ?? form.id ?? "";
}

/** Each form inside another form under `root`, as "outer > inner" by accessible name. */
export function nestedForms(root: ParentNode): string[] {
  return [...root.querySelectorAll("form form")].map((inner) => {
    const outer = inner.parentElement?.closest("form");
    return `${outer ? name(outer) || "(unnamed form)" : "?"} > ${name(inner) || "(unnamed form)"}`;
  });
}

/**
 * Watches `document` for a form inside a form, at any moment, until stopped.
 * @internal The test setups here and on the website call it.
 */
export function watchNestedForms(document: Document): {problems: () => string[]; stop: () => void} {
  flags[expectedKey] = false;
  const seen = new Set<string>();
  const check = () => {
    for (const found of nestedForms(document)) seen.add(found);
  };
  const observer = new MutationObserver(check);
  observer.observe(document, {childList: true, subtree: true});
  check();
  return {
    problems: () => {
      check();
      return flags[expectedKey] === true ? [] : [...seen];
    },
    stop: () => observer.disconnect(),
  };
}

/**
 * For a test of the guard itself: the form it nests on purpose does not fail it.
 * @internal The test setups here and on the website call it.
 */
export function expectNestedFormInThisTest(): void {
  flags[expectedKey] = true;
}

/**
 * The failure for forms drawn inside forms.
 * @internal The test setups here and on the website call it.
 */
export function nestedFormsFailure(problems: readonly string[]): string {
  return `A form was drawn inside another form (${problems.join("; ")}). The browser stops the inner form's submit at the ` +
    "outer form, so its onSubmit never runs and the page reloads. Draw it outside the outer form: a sheet opened " +
    "inside a CatchForm (CatchAdaptiveSheet) already does.";
}
