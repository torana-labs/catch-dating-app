// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";
const read = (path: string) => fs.readFileSync(fileURLToPath(new URL(path, import.meta.url)), "utf8");
const dart = read("../../../catch_ui/lib/src/components/catch_toggle_input.dart");
const css = read("./CatchToggleInput.module.css"), ts = read("./CatchToggleInput.tsx");
describe("CatchToggleInput matches the phone apps' switch", () => {
  it("has one constructor and a controlled, nullable callback", () => {
    expect(dart).toContain("const CatchToggleInput({"); expect(dart).not.toMatch(/const CatchToggleInput\./u);
    expect(dart).toContain("final ValueChanged<bool>? onChanged;"); expect(ts).toContain("((value: boolean) => void) | null");
    expect(ts).toContain('role="switch"'); expect(ts).not.toMatch(/recipe\??:/u);
  });
  it("takes its one size from the shared size tokens", () => {
    expect(dart).toContain("GeneratedCatchSizeTokens.switchW");
    for (const side of ["w", "h"]) expect(css).toContain(`var(--catch-size-switch-${side})`);
    expect(css).toContain("var(--catch-interaction-ios-minimum-extent)");
  });
  it("uses the same colors, and stays still under reduced motion", () => {
    for (const [native, web] of [["t.primary", "theme-primary"], ["t.onPrimary", "theme-on-primary"], ["t.switchOff", "theme-switch-off"]]) {
      expect(dart).toContain(native); expect(css).toContain(`var(--catch-${web})`);
    }
    expect(css).toMatch(/prefers-reduced-motion: reduce[\s\S]*transition: none/u);
    expect(css).toContain("inset-inline-start: calc(");
  });
});
