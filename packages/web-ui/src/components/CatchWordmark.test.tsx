import {cleanup, render, screen} from "@testing-library/react";
import fs from "node:fs";
import path from "node:path";
import {afterEach, describe, expect, it} from "vitest";
import {CatchWordmark} from "./CatchWordmark";
import {catchWordmarkOutline} from "./catchWordmarkOutline";

afterEach(cleanup);

const read = (file: string) => fs.readFileSync(path.join(__dirname, file), "utf8");
const block = (source: string, selector: string) => {
  const start = source.indexOf(`${selector} {`);
  return start < 0 ? "" : source.slice(start, source.indexOf("}", start));
};

describe("CatchWordmark", () => {
  it("draws the brand with an optional sub-brand on one line, as a link when given an href", () => {
    render(<CatchWordmark href="/host/" subBrand="for hosts">Lantern</CatchWordmark>);
    const link = screen.getByRole("link", {name: "Lantern for hosts"});
    expect(link.getAttribute("href")).toBe("/host/");
    expect(link.dataset.size).toBe("bar");
  });

  it("paints the generated outline, hidden from screen readers, which read the words", () => {
    const {container} = render(<CatchWordmark>Lantern</CatchWordmark>);
    const svg = container.querySelector("svg");
    expect(svg?.getAttribute("aria-hidden")).toBe("true");
    expect(svg?.querySelector("path")?.getAttribute("d")).toBe(catchWordmarkOutline.path);
    expect(svg?.querySelector("path")?.getAttribute("fill")).toBe("currentColor");
    expect(container.textContent).toBe("Lantern");
    // The drawn product line is a picture of the words the hidden name reads.
    render(<CatchWordmark subBrand="Host">Lantern</CatchWordmark>);
    expect(screen.getByText("Host").getAttribute("aria-hidden")).toBe("true");
  });

  it("sizes the mark in em from the outline, on the baseline, at the canvas sizes", () => {
    const sheet = read("CatchWordmark.module.css");
    const mark = block(sheet, ".mark");
    expect(mark).toContain("width: var(--catch-wordmark-ink-width)");
    expect(mark).toContain("vertical-align: var(--catch-wordmark-ink-drop)");
    // A narrow card shrinks the mark rather than overflow it.
    expect(mark).toContain("max-width: 100%");
    // A product line of several words spaces them as every display role does.
    expect(block(sheet, ".wordmark")).toContain("word-spacing: var(--catch-font-word-spacing-voice)");
    expect(block(sheet, '.wordmark[data-size="bar"]')).toContain("font-size: var(--catch-website-wordmark-bar-size)");
    const band = sheet.slice(sheet.indexOf('.wordmark[data-size="band"] {'));
    expect(band).toContain("var(--catch-website-wordmark-footer-size-fluid)");
    // The product line is lowercase coral on the bar, the band's own colour under it.
    expect(block(sheet, ".sub")).toContain("color: var(--catch-theme-deep-coral)");
    expect(block(sheet, ".sub")).toContain("text-transform: lowercase");
    expect(block(sheet, '.wordmark[data-size="band"] .sub')).toContain("color: inherit");
  });

  it("is the only wordmark in the top bar and the footer: neither types the brand itself", () => {
    for (const file of ["CatchTopBar.tsx", "CatchSiteFooter.tsx"]) {
      const source = read(file);
      expect(source, file).toContain("<CatchWordmark");
      expect(source, file).not.toMatch(/className=\{styles\.brand\}/);
    }
  });
});
