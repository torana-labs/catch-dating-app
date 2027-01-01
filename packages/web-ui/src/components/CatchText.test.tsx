import {cleanup, render, screen} from "@testing-library/react";
import {renderToString} from "react-dom/server";
import {afterEach, describe, expect, it} from "vitest";
import {catchTextRoles, catchTextTones, catchTextVariants, type CatchSizeClass, type CatchTextVariant} from "./catchCoreVocabulary";
import {CatchRoot} from "./CatchRoot";
import {CatchText} from "./CatchText";

afterEach(cleanup);

describe("CatchText", () => {
  it("defaults to a span in the body role that inherits its colour", () => {
    render(<CatchText>Doors open at eight.</CatchText>);
    const text = screen.getByText("Doors open at eight.");
    expect(text.tagName).toBe("SPAN");
    expect(text.dataset).toMatchObject({variant: "body", tone: "inherit"});
    for (const attribute of ["data-align", "data-numeric", "data-clamp", "style"]) expect(text.hasAttribute(attribute)).toBe(false);
  });

  it("renders each of the 22 roles as itself", () => {
    for (const role of catchTextRoles) {
      render(<CatchText variant={role}>{role}</CatchText>);
      const text = screen.getByText(role);
      expect(text.dataset.variant).toBe(role);
      expect(text.tagName).toBe("SPAN");
    }
  });

  it("draws the web-only display-giant role at every size class", () => {
    for (const size of ["compact", "medium", "expanded"] as const) {
      render(<CatchRoot size={size}><CatchText as="h2" numeric variant="display-giant">{`5% ${size}`}</CatchText></CatchRoot>);
      const text = screen.getByText(`5% ${size}`);
      expect(text.dataset.variant).toBe("display-giant");
      expect(text.tagName).toBe("H2");
    }
  });

  it("tells a display-giant text figure its length, so its size holds it to its container", () => {
    render(<CatchText numeric variant="display-giant">5%</CatchText>);
    expect(screen.getByText("5%").style.getPropertyValue("--catch-text-giant-chars")).toBe("2");
    render(<CatchText variant="display-hero">Sample</CatchText>);
    expect(screen.getByText("Sample").style.getPropertyValue("--catch-text-giant-chars")).toBe("");
  });

  const responsive: Array<[CatchTextVariant, CatchSizeClass, string, string]> = [
    ["page-title", "compact", "display-title", "H1"],
    ["page-title", "medium", "display-lg", "H1"],
    ["page-title", "expanded", "display-xl", "H1"],
    ["section-title", "compact", "display-sm", "H2"],
    ["section-title", "medium", "display-sm", "H2"],
    ["section-title", "expanded", "display-section", "H2"],
    ["hero", "compact", "display-lg", "H1"],
    ["hero", "medium", "display-xl", "H1"],
    ["hero", "expanded", "display-hero", "H1"],
  ];
  for (const [variant, size, role, element] of responsive) {
    it(`resolves ${variant} to ${role} on ${size}, as an ${element.toLowerCase()}`, () => {
      render(<CatchRoot size={size}><CatchText variant={variant}>Tonight</CatchText></CatchRoot>);
      const text = screen.getByText("Tonight");
      expect(text.dataset.variant).toBe(role);
      expect(text.tagName).toBe(element);
    });
  }

  it("names a responsive role for the stylesheet to size until the root has measured itself", () => {
    const html = renderToString(<CatchRoot><CatchText variant="hero">Tonight</CatchText><CatchText variant="body">Now</CatchText></CatchRoot>);
    expect(html).toContain('data-variant="hero"');
    expect(html).toContain('data-variant="body"');
  });

  it("swaps in the shorter text on phones, and holds both for the stylesheet until measured", () => {
    const text = <CatchText as="h1" compactText="Short">The long line</CatchText>;
    const {rerender} = render(<CatchRoot size="compact">{text}</CatchRoot>);
    expect(screen.getByRole("heading").innerHTML).toBe("Short");
    rerender(<CatchRoot size="medium">{text}</CatchRoot>);
    expect(screen.getByRole("heading").innerHTML).toBe("The long line");
    expect(renderToString(<CatchRoot>{text}</CatchRoot>)).toMatch(/Short<\/span><span[^>]*data-from="medium"[^>]*>The long line/);
  });

  it("resolves the responsive roles as compact outside a root", () => {
    render(<CatchText variant="page-title">Tonight</CatchText>);
    expect(screen.getByRole("heading", {level: 1}).dataset.variant).toBe("display-title");
  });

  it("covers the 25 variants", () => {
    expect(catchTextVariants).toHaveLength(25);
  });

  it("renders the element the caller chooses", () => {
    render(<><CatchText as="p" variant="page-title">Paragraph</CatchText><CatchText as="label" htmlFor="name">Name</CatchText></>);
    expect(screen.getByText("Paragraph").tagName).toBe("P");
    expect(screen.getByText("Name").getAttribute("for")).toBe("name");
  });

  it("records tone, alignment, tabular figures and a clamp", () => {
    render(<CatchText align="center" className="extra" maxLines={2} numeric style={{minWidth: 10}} tone="danger">Payment failed</CatchText>);
    const text = screen.getByText("Payment failed");
    expect(text.dataset).toMatchObject({tone: "danger", align: "center", numeric: "", clamp: ""});
    expect(text.className).toContain("extra");
    expect(text.style.getPropertyValue("-webkit-line-clamp")).toBe("2");
    expect(text.style.minWidth).toBe("10px");
  });

  it("ignores a clamp that is not positive", () => {
    render(<CatchText maxLines={0}>Unclamped</CatchText>);
    expect(screen.getByText("Unclamped").hasAttribute("data-clamp")).toBe(false);
  });

  it("takes every tone", () => {
    for (const tone of catchTextTones) {
      render(<CatchText tone={tone}>{tone}</CatchText>);
      expect(screen.getByText(tone).dataset.tone).toBe(tone);
    }
  });

  it("keeps a trailing icon on the line of the last word", () => {
    render(<CatchText as="h2" trailing={<i role="img" aria-label="Verified" />}>Lantern Lane Supper Society</CatchText>);
    const heading = screen.getByRole("heading", {level: 2, name: "Lantern Lane Supper Society\u00a0Verified"});
    const seal = screen.getByRole("img", {name: "Verified"});
    const kept = [...heading.children].find((child) => child.contains(seal));
    expect(kept?.textContent).toBe("Society\u00a0");
    render(<CatchText as="h3" trailing={<i role="img" aria-label="Open" />}>Quizzers</CatchText>);
    expect(screen.getByRole("heading", {level: 3}).textContent).toBe("Quizzers\u00a0");
  });
});
