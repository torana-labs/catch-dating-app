import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import type React from "react";
import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchIndexRow} from "./CatchIndexRow";
import {CatchSection} from "./CatchSection";

afterEach(cleanup);

describe("CatchSection", () => {
  it("joins CatchIndexRow children with timeline={true}", () => {
    const {container} = render(
      <CatchSection count={2} timeline title="Run of show">
        <CatchIndexRow density="regular" marker={{tone: "muted"}} time="6:00 PM" title="Before doors" />
        <CatchIndexRow density="regular" marker={{kind: "ring"}} time="6:30 PM" title="Doors open" />
      </CatchSection>,
    );
    const list = container.querySelector("[data-timeline]") as HTMLElement;
    expect(list.dataset.timeline).toBe("rows");
    expect(list.hasAttribute("role")).toBe(false);
    expect(list.children).toHaveLength(2);
    expect(screen.getByRole("heading", {name: /Run of show/})).toBeTruthy();
  });

  it("still draws a list of steps itself", () => {
    const {container} = render(<CatchSection timeline={[{title: "Applied", state: "done"}, {title: "Paid", state: "next"}]} />);
    expect((container.querySelector("[data-timeline]") as HTMLElement).dataset.timeline).toBe("");
    expect(screen.getAllByRole("listitem")).toHaveLength(2);
  });

  it("makes a kicker with no title the section label", () => {
    render(<CatchSection kicker="Arriving"><span>Asha</span></CatchSection>);
    expect(screen.getByRole("heading", {level: 2, name: "Arriving"})).toBeTruthy();
  });

  it("keeps the room between spaced cards in columns, where lines go", () => {
    const placement = (section: React.ReactElement) =>
      (render(section).container.querySelector("[data-dividers]") as HTMLElement).dataset.dividers;
    expect(placement(<CatchSection dividers="spaced"><span>Asha</span></CatchSection>)).toBe("spaced");
    expect(placement(<CatchSection columns={2} dividers="spaced"><span>Asha</span></CatchSection>)).toBe("spaced");
    expect(placement(<CatchSection columns={2} dividers="all"><span>Asha</span></CatchSection>)).toBe("none");
  });

  it("tints the tile's own list, not a list inside one of its rows", () => {
    const css = fs.readFileSync(path.join(path.dirname(fileURLToPath(import.meta.url)), "CatchSection.module.css"), "utf8");
    const selector = css.match(/^\.section\[data-container="tile"\].*\.list(?= \{)/mu)?.[0] ?? "";
    const {container} = render(
      <CatchSection container="tile" title="Outer"><CatchSection title="Inner"><p>Row</p></CatchSection></CatchSection>,
    );
    const lists = [...container.querySelectorAll("[data-dividers]")];
    const className = (part: string) => `[class*="${part}"]`;
    const tinted = container.querySelectorAll(selector.replace(".section", className("section")).replace(".list", className("list")));
    expect(lists).toHaveLength(2);
    expect([...tinted]).toEqual([lists[0]]);
  });

  it("shows the empty slot without children", () => {
    render(<CatchSection empty="Nothing here yet" title="2 · You approve" />);
    expect(screen.getByText("Nothing here yet")).toBeTruthy();
  });

  it("marks a large title only when asked", () => {
    const {container, rerender} = render(<CatchSection title="Good to know"><p>Row</p></CatchSection>);
    expect(container.querySelector("section")!.hasAttribute("data-size")).toBe(false);
    rerender(<CatchSection size="lg" title="Good to know"><p>Row</p></CatchSection>);
    expect(container.querySelector("section")!.dataset.size).toBe("lg");
  });

  it("tells its rows that they sit in the grey box it draws", () => {
    const row = (label: string) => <CatchIndexRow badge={{label}} density="regular" href="/event/" title="Sunday run" />;
    render(
      <>
        <CatchSection title="On the page">{row("Plain")}</CatchSection>
        <CatchSection container="tile" title="In a box">{row("Boxed")}</CatchSection>
      </>,
    );
    const ground = (label: string) => screen.getByText(label).closest("[data-on]")?.getAttribute("data-on");
    expect(ground("Plain")).toBe("ground");
    expect(ground("Boxed")).toBe("tile");
  });
});
