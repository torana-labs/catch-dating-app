import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, expect, it} from "vitest";
import {CatchAdminEntryLayout} from "./CatchAdminEntryLayout";

afterEach(cleanup);

it("frames the page's content in one panel", () => {
  render(<CatchAdminEntryLayout><h1>Admin</h1></CatchAdminEntryLayout>);
  const page = screen.getByRole("main");
  expect(page.hasAttribute("aria-busy")).toBe(false);
  expect(page.querySelector("section")?.contains(screen.getByRole("heading", {name: "Admin"}))).toBe(true);
});

it("reports a busy page and leaves its content without a panel", () => {
  render(<CatchAdminEntryLayout busy>Checking your access</CatchAdminEntryLayout>);
  const page = screen.getByRole("main");
  expect(page.getAttribute("aria-busy")).toBe("true");
  expect(page.querySelector("section")).toBeNull();
});
