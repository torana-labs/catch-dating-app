import {describe, expect, it} from "vitest";
import {expectNestedFormInThisTest, nestedForms, watchNestedForms} from "./nestedForms";

describe("nestedForms", () => {
  it("names each form drawn inside another", () => {
    const root = document.createElement("div");
    root.innerHTML = "<form aria-label='Page'><div></div></form>";
    const inner = document.createElement("form");
    inner.setAttribute("aria-label", "Code");
    root.querySelector("div")!.append(inner);
    expect(nestedForms(root)).toEqual(["Page > Code"]);
  });

  it("catches a form that was nested only for a moment", async () => {
    const watch = watchNestedForms(document);
    const outer = document.body.appendChild(document.createElement("form"));
    outer.setAttribute("aria-label", "Page");
    const inner = outer.appendChild(document.createElement("form"));
    await Promise.resolve();
    inner.remove();
    outer.remove();
    expect(nestedForms(document)).toEqual([]);
    const problems = watch.problems();
    watch.stop();
    expectNestedFormInThisTest();
    expect(problems).toEqual(["Page > (unnamed form)"]);
  });
});
