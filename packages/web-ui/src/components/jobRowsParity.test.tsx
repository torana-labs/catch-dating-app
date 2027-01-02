import fs from "node:fs";
import path from "node:path";
import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchFactRow} from "./CatchFactRow";
import {CatchLinkRow} from "./CatchLinkRow";
import {CatchPersonRow} from "./CatchPersonRow";
import {CatchTaskRow} from "./CatchTaskRow";

// The apps' rows by their job are the reference: the web has the same names, and no option they lack
// except what only a page needs (a link, and the row open in the pane beside the list).
const root = path.resolve(process.cwd().replace(/packages\/web-ui.*$/u, ""));
const read = (file: string) => fs.readFileSync(path.join(root, file), "utf8");
const webOnly = new Set(["href", "selected"]);

afterEach(cleanup);

describe("rows by their job", () => {
  it.each([["CatchLinkRow", "catch_link_row"], ["CatchFactRow", "catch_fact_row"],
    ["CatchTaskRow", "catch_task_row"], ["CatchPersonRow", "catch_person_row"]])("%s takes the options of the apps' row", (name, file) => {
    const dart = read(`packages/catch_ui/lib/src/components/${file}.dart`);
    const props = read(`packages/web-ui/src/components/${name}.tsx`).split(`interface ${name}Props {`)[1]!.split("\n}")[0]!;
    const names = [...props.matchAll(/^ {2}(\w+)\??:/gmu)].map((match) => match[1]!);
    expect(names.length).toBeGreaterThan(3);
    for (const option of names) if (!webOnly.has(option)) expect(dart, option).toMatch(new RegExp(`\\bthis\\.${option}\\b`, "u"));
  });

  it("keeps a link row's chevron while it can't open", () => {
    const {container} = render(<><CatchLinkRow onTap={vi.fn()} title="Open" /><CatchLinkRow onTap={null} title="Closed" /></>);
    expect(container.querySelectorAll("svg")).toHaveLength(2);
    expect(screen.getAllByRole("button")).toHaveLength(1);
  });

  it("puts a short value beside its label and a long one under it, whole", () => {
    const address = "The Loft, 4 Hill Lane, near the old market, Indore";
    render(<><CatchFactRow label="Paid on" value="3 Nov" /><CatchFactRow label="Where" value={address} /></>);
    expect(screen.getByText("3 Nov").className).toContain("value");
    expect(screen.getByText(address).className).not.toContain("value");
  });

  it("names whom a person's buttons are about", () => {
    render(<CatchPersonRow action={{label: "Edit", onPressed: vi.fn(), semanticLabel: "Edit Kavya Rao"}} name="Kavya Rao"
      secondAction={{label: "Review", onPressed: vi.fn(), semanticLabel: "Review Kavya Rao"}} />);
    expect(screen.getByRole("button", {name: "Edit Kavya Rao"})).toBeTruthy();
    expect(screen.getByRole("button", {name: "Review Kavya Rao"})).toBeTruthy();
  });

  it("does a task with its button, and then the row itself is not one", () => {
    const send = vi.fn();
    render(<CatchTaskRow action={{label: "Send", onPressed: send}} title="Reply to them" />);
    screen.getByRole("button", {name: "Send"}).click();
    expect(send).toHaveBeenCalledOnce();
    expect(screen.getAllByRole("button")).toHaveLength(1);
  });
});
