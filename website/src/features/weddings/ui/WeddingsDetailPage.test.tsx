import {cleanup, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {weddingSampleCopy} from "@content/weddingsSample";
import {weddingsDetailOrder, weddingsDetailPages, weddingsPagesCopy as copy} from "@content/weddingsPages";
import {weddingsDetailPageFor} from "../model/weddingsDetailModel";
import {WeddingsDetailPage} from "./WeddingsDetailPage";

afterEach(cleanup);

describe("the pages under Catch for weddings", {timeout: 20_000}, () => {
  it.each(weddingsDetailOrder)("%s shows its chapters, the other pages, and links only to parts of the sample that exist", (id) => {
    const page = weddingsDetailPages[id];
    render(<WeddingsDetailPage captures={{}} page={id} />);
    expect(screen.getByRole("heading", {level: 1}).textContent).toBe(page.title);
    for (const chapter of page.chapters) expect(screen.getByRole("heading", {level: 2, name: chapter.title})).toBeTruthy();
    const more = within(screen.getByRole("region", {name: copy.moreTitle}));
    expect(more.queryByText(page.name)).toBeNull();
    for (const other of weddingsDetailOrder.filter((item) => item !== id)) expect(more.getByText(weddingsDetailPages[other].name)).toBeTruthy();
    const samples = screen.getAllByRole("link").map((link) => link.getAttribute("href") ?? "").filter((href) => href.startsWith("/weddings/sample/#"));
    expect(samples.length).toBeGreaterThan(0);
    for (const href of samples) expect(Object.keys(weddingSampleCopy.views)).toContain(href.split("#")[1]);
    expect(weddingsDetailPageFor(page.path)).toBe(id);
  });

  it("leads the privacy page with when IDs go, and names no price anywhere", () => {
    expect(weddingsDetailPages.privacy.title).toBe("IDs are deleted three days after checkout.");
    expect(JSON.stringify(weddingsDetailPages)).not.toMatch(/₹|\bprice/iu);
  });

  it("claims nothing that does not run: no live flight status, trains or amounts on bills", () => {
    expect(JSON.stringify(weddingsDetailPages)).not.toMatch(/live flight|\btrain|tracked live|tickets? (?:become|read)|\brates?\b/iu);
  });
});
