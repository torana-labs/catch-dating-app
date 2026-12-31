import {cleanup, render, screen} from "@testing-library/react";
import {renderToString} from "react-dom/server";
import {afterEach, describe, expect, it} from "vitest";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";

afterEach(cleanup);

describe("CatchStack", () => {
  it("defaults to a column div with the 12 gap", () => {
    render(<CatchStack data-testid="stack"><span>A</span></CatchStack>);
    const stack = screen.getByTestId("stack");
    expect(stack.tagName).toBe("DIV");
    expect(stack.dataset).toMatchObject({direction: "column", gap: "12"});
    for (const attribute of ["data-align", "data-justify", "data-wrap", "data-equal"]) expect(stack.hasAttribute(attribute)).toBe(false);
  });

  it("carries direction, gap, alignment, justification, wrap, equal and element", () => {
    render(<CatchStack align="baseline" as="ul" className="extra" data-testid="stack" direction="row" equal gap="section" justify="between" wrap><li>One</li></CatchStack>);
    const stack = screen.getByTestId("stack");
    expect(stack.tagName).toBe("UL");
    expect(stack.className).toContain("extra");
    expect(stack.dataset).toMatchObject({align: "baseline", direction: "row", equal: "", gap: "section", justify: "between", wrap: ""});
  });

  it("breaks an equal row with a minimum share into full lines", () => {
    render(
      <>
        <CatchStack data-testid="pair" direction="row" equal gap={8} minShare={140}><span>A</span><span>B</span></CatchStack>
        <CatchStack data-testid="column" equal minShare={140}><span>A</span><span>B</span></CatchStack>
        <CatchStack data-testid="wrapped" direction="row" equal minShare={140} wrap><span>A</span><span>B</span></CatchStack>
        <CatchStack data-testid="plain" direction="row" equal><span>A</span><span>B</span></CatchStack>
      </>,
    );
    const pair = screen.getByTestId("pair");
    expect(pair.dataset.minShare).toBe("");
    // Two to a line from 288px (140 + 8 + 140), and a line each below it.
    expect(pair.style.getPropertyValue("--catch-stack-share"))
      .toBe("min(100%, max((100% - 8px) / 2 - 0.5px, (288px - 100%) * 9999))");
    for (const id of ["column", "wrapped", "plain"]) {
      expect(screen.getByTestId(id).hasAttribute("data-min-share")).toBe(false);
      expect(screen.getByTestId(id).style.getPropertyValue("--catch-stack-share")).toBe("");
    }
  });

  it("offers only line lengths that leave every line full, with a named gap at its size", () => {
    render(
      <CatchRoot size="expanded">
        <CatchStack data-testid="four" direction="row" equal gap="section" minShare={96}><span>A</span><span>B</span>{null}<span>C</span><span>D</span></CatchStack>
        <CatchStack data-testid="three" direction="row" equal gap={8} minShare={96}><span>A</span><span>B</span><span>C</span></CatchStack>
      </CatchRoot>,
    );
    const share = (id: string) => screen.getByTestId(id).style.getPropertyValue("--catch-stack-share");
    expect(share("four")).toBe("min(100%, max((100% - 120px) / 4 - 0.5px, (504px - 100%) * 9999), max((100% - 40px) / 2 - 0.5px, (232px - 100%) * 9999))");
    expect(share("three")).toBe("min(100%, max((100% - 16px) / 3 - 0.5px, (304px - 100%) * 9999))");
  });

  it("takes the website's own gaps and a hairline above", () => {
    render(
      <>
        <CatchStack data-testid="rail" gap={14} />
        <CatchStack data-testid="main" dividerAbove gap="profile" />
      </>,
    );
    expect(screen.getByTestId("rail").dataset.gap).toBe("14");
    expect(screen.getByTestId("rail").hasAttribute("data-divider-above")).toBe(false);
    expect(screen.getByTestId("main").dataset).toMatchObject({dividerAbove: "", gap: "profile"});
  });

  it("stacks a row into a column below collapseBelow, keeping only a center or end alignment", () => {
    render(
      <CatchRoot size="compact">
        <CatchStack align="center" collapseBelow="medium" data-testid="centered" direction="row" equal />
        <CatchStack align="stretch" collapseBelow="medium" data-testid="stretched" direction="row" equal />
      </CatchRoot>,
    );
    expect(screen.getByTestId("centered").dataset).toMatchObject({direction: "column", align: "center"});
    expect(screen.getByTestId("centered").hasAttribute("data-equal")).toBe(false);
    expect(screen.getByTestId("stretched").hasAttribute("data-align")).toBe(false);
  });

  it("keeps the row at and above collapseBelow", () => {
    render(
      <CatchRoot size="medium">
        <CatchStack collapseBelow="medium" data-testid="medium" direction="row" equal />
        <CatchStack collapseBelow="expanded" data-testid="expanded" direction="row" equal />
      </CatchRoot>,
    );
    expect(screen.getByTestId("medium").dataset).toMatchObject({direction: "row", equal: ""});
    expect(screen.getByTestId("expanded").dataset.direction).toBe("column");
  });

  it("collapses outside a root, which is compact", () => {
    render(<CatchStack collapseBelow="medium" data-testid="stack" direction="row" />);
    expect(screen.getByTestId("stack").dataset.direction).toBe("column");
  });

  it("draws the whole row for the stylesheet to stack until the root has measured itself", () => {
    const html = renderToString(
      <CatchRoot><CatchStack align="center" collapseBelow="expanded" direction="row" equal railWidth="wide" /></CatchRoot>);
    expect(html).toContain('data-collapse-below="expanded"');
    expect(html).toContain('data-direction="row"');
    expect(html).toContain('data-equal=""');
    expect(html).toContain('data-rail="wide"');
    // A known size needs no media query.
    render(<CatchRoot size="expanded"><CatchStack collapseBelow="expanded" data-testid="known" direction="row" /></CatchRoot>);
    expect(screen.getByTestId("known").hasAttribute("data-collapse-below")).toBe(false);
    expect(renderToString(<CatchRoot><CatchStack collapseBelow="expanded" /></CatchRoot>)).not.toContain("data-collapse-below");
  });

  it("never collapses a column", () => {
    render(<CatchRoot size="compact"><CatchStack align="stretch" collapseBelow="expanded" data-testid="stack" /></CatchRoot>);
    expect(screen.getByTestId("stack").dataset).toMatchObject({direction: "column", align: "stretch"});
  });

  it("keeps a fixed rail beside the rest of a row (E1), on the end by default", () => {
    render(
      <CatchRoot size="expanded">
        <CatchStack collapseBelow="expanded" data-testid="booking" direction="row" railWidth="narrow" stickyRail><main /><aside /></CatchStack>
        <CatchStack data-testid="organizer" direction="row" railSide="start" railWidth="wide"><aside /><main /></CatchStack>
        <CatchStack data-testid="rating" direction="row" railSide="start" railWidth="sidebar"><div /><div /></CatchStack>
      </CatchRoot>,
    );
    expect(screen.getByTestId("rating").dataset).toMatchObject({rail: "sidebar", railSide: "start"});
    expect(screen.getByTestId("booking").dataset).toMatchObject({rail: "narrow", railSide: "end", stickyRail: ""});
    expect(screen.getByTestId("organizer").dataset).toMatchObject({rail: "wide", railSide: "start"});
    expect(screen.getByTestId("organizer").hasAttribute("data-sticky-rail")).toBe(false);
  });

  it("steps a set of cards by its own width, never past the cards it has", () => {
    render(<>
      <CatchStack columns={4} data-testid="tiles"><p>One</p>{null}<p>Two</p><p>Three</p></CatchStack>
      <CatchStack aria-label="Photos" as="ul" columns={2} compactColumns={2} gap={8}><p>One</p>{null}<p>Two</p><p>Three</p></CatchStack>
    </>);
    const tiles = screen.getByTestId("tiles");
    expect(tiles.dataset).toMatchObject({columns: "3", compactColumns: "1", gap: "12"});
    expect(tiles.children).toHaveLength(3);
    const photos = screen.getByRole("list", {name: "Photos"});
    expect(photos.dataset).toMatchObject({columns: "2", compactColumns: "2", gap: "8"});
    expect(screen.getAllByRole("listitem")).toHaveLength(3);
  });

  it("drops the rail when the row stacks, and on a column", () => {
    render(
      <CatchRoot size="medium">
        <CatchStack collapseBelow="expanded" data-testid="stacked" direction="row" railWidth="narrow" stickyRail />
        <CatchStack data-testid="column" railWidth="narrow" />
      </CatchRoot>,
    );
    for (const id of ["stacked", "column"]) {
      for (const attribute of ["data-rail", "data-rail-side", "data-sticky-rail"]) expect(screen.getByTestId(id).hasAttribute(attribute)).toBe(false);
    }
  });

  it("scrolls a wrapping row on a phone only when asked", () => {
    render(<><CatchStack data-testid="scrolls" direction="row" scrollOnCompact wrap /><CatchStack data-testid="wraps" direction="row" wrap /></>);
    expect(screen.getByTestId("scrolls").hasAttribute("data-scroll-on-compact")).toBe(true);
    expect(screen.getByTestId("wraps").hasAttribute("data-scroll-on-compact")).toBe(false);
  });
});
