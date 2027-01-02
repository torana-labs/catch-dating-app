import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchNoteCard} from "./CatchNoteCard";

afterEach(cleanup);

describe("CatchNoteCard", () => {
  it("shows when it was posted and the note, unpinned by default", () => {
    render(<CatchNoteCard body="Supper club tickets go to followers first." when="5 days ago" />);
    const note = screen.getByRole("article");
    expect(note.textContent).toContain("5 days ago");
    expect(note.textContent).toContain("Supper club tickets go to followers first.");
    expect(note.hasAttribute("data-pinned")).toBe(false);
    expect(screen.queryByText("Pinned")).toBeNull();
  });

  it("marks a pinned note", () => {
    render(<CatchNoteCard body="Quizzy Rascals won for the third week running." pinned when="2 days ago" />);
    expect(screen.getByRole("article").hasAttribute("data-pinned")).toBe(true);
    expect(screen.getByText("Pinned").closest("[data-on]")?.getAttribute("data-on")).toBe("tile");
  });
});
