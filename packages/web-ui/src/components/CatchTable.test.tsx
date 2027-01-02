import {cleanup, fireEvent, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchRoot} from "./CatchRoot";
import {CatchTable, type CatchTableColumn} from "./CatchTable";
import {CatchViewport} from "./CatchViewport";

afterEach(cleanup);

interface Row {
  key: string;
  item: {title: string; subtitle: string};
  type: {label: string};
  reply: {label: string; tone: "success"};
  waiting: {text: string; tone: "danger"} | string;
}

const rows: Row[] = [
  {key: "moonmoth", item: {title: "Moonmoth", subtitle: "Weekly social nights"}, type: {label: "Listing"}, reply: {label: "Replied", tone: "success"}, waiting: {text: "3 days", tone: "danger"}},
  {key: "harbor", item: {title: "Quayside Supper", subtitle: "Enquiry"}, type: {label: "Enquiry"}, reply: {label: "Replied", tone: "success"}, waiting: "1 day"},
];
const columns: CatchTableColumn<Row>[] = [
  {key: "item", label: "Item", kind: "title"},
  {key: "type", label: "Type", kind: "badge"},
  {key: "reply", label: "Reply", kind: "marker"},
  {key: "waiting", label: "Waiting", sort: "desc", align: "end"},
];

describe("CatchTable", () => {
  it("draws title, badge, marker and toned cells with a sort arrow and the selected row", () => {
    const onRowPressed = vi.fn();
    render(<CatchTable columns={columns} label="Inbox" onRowPressed={onRowPressed} rows={rows} selectedKey="moonmoth" />);
    const table = screen.getByRole("table", {name: "Inbox"});
    expect(within(table).getByRole("columnheader", {name: /Waiting/u}).getAttribute("aria-sort")).toBe("descending");
    expect(within(table).getByText("Weekly social nights")).toBeTruthy();
    expect(within(table).getAllByRole("img", {name: "Replied"})).toHaveLength(2);
    expect(within(table).getByText("3 days").dataset.tone).toBe("danger");
    const [, first, second] = within(table).getAllByRole("row");
    expect(first!.getAttribute("aria-selected")).toBe("true");
    fireEvent.click(second!);
    fireEvent.keyDown(second!, {key: "Enter"});
    expect(onRowPressed).toHaveBeenCalledTimes(2);
    expect(onRowPressed).toHaveBeenCalledWith(rows[1]);
  });

  it("folds into list rows on phones", () => {
    render(<CatchViewport sizeClass="compact"><CatchTable columns={columns} label="Inbox" onRowPressed={() => undefined} rows={rows} /></CatchViewport>);
    expect(screen.queryByRole("table")).toBeNull();
    const list = screen.getByRole("list", {name: "Inbox"});
    expect(within(list).getAllByRole("listitem")).toHaveLength(2);
    expect(within(list).getByText("Moonmoth")).toBeTruthy();
    expect(within(list).getByText("Weekly social nights")).toBeTruthy();
  });

  it("scrolls on a website page too narrow for it, and keeps its column names", () => {
    const wide = [...columns, {key: "more", label: "More"}, {key: "most", label: "Most"}] as typeof columns;
    const scrolls = (size: "compact" | "expanded") => {
      cleanup();
      render(<CatchRoot size={size} theme="day"><CatchTable columns={wide} label="Rooms" rows={rows} /></CatchRoot>);
      expect(screen.getByRole("table")).toBeTruthy();
      return screen.getByRole("region").hasAttribute("data-scrolls");
    };
    expect([scrolls("compact"), scrolls("expanded")]).toEqual([true, false]);
  });

  it("lets a column choose its place in a phone's row, and marks no row there", () => {
    const placed = [
      {key: "event", label: "Event", kind: "title"}, {key: "when", label: "When", onPhone: "line"},
      {key: "status", label: "Status", onPhone: "end"}, {key: "city", label: "City"},
    ] as const;
    const {container} = render(<CatchViewport sizeClass="compact"><CatchTable columns={placed} label="Events" onRowPressed={() => undefined}
      rows={[{id: "a", event: {title: "Padel mixer", subtitle: "Harbour Padel"}, when: {text: "Wed, 7:00 PM"}, status: {text: "Full"}, city: "Mumbai"}]}
      selectedKey="a" /></CatchViewport>);
    const row = screen.getByRole("listitem");
    expect(row.textContent).toContain("Harbour Padel · Wed, 7:00 PM");
    expect(row.textContent).toContain("Full");
    expect(row.textContent).not.toContain("Mumbai");
    expect(container.querySelector("[aria-current], [aria-selected='true']")).toBeNull();
  });

  it("keeps the second of two columns on phones when the title has its own second line", () => {
    render(<CatchViewport sizeClass="compact"><CatchTable label="Bookings" rows={[{id: "a", who: {title: "Kavya Rao", subtitle: "Sunday, 11:00"}, state: "To confirm"}]}
      columns={[{key: "who", label: "Host", kind: "title"}, {key: "state", label: "State"}]} /></CatchViewport>);
    const row = within(screen.getByRole("list", {name: "Bookings"})).getByRole("listitem");
    expect(row.textContent).toContain("Sunday, 11:00");
    expect(row.textContent).toContain("To confirm");
  });

  it("keeps every column on phones when no press opens the rest", () => {
    const months = [{id: "a", month: {title: "June", subtitle: "12 organizers"}, first: "₹40k", second: "₹52k"}];
    const read = [{key: "month", label: "Started in", kind: "title"}, {key: "first", label: "Month 1", kind: "number"}, {key: "second", label: "Month 2", kind: "number"}] as const;
    const draw = (onRowPressed?: () => void) => render(<CatchViewport sizeClass="compact"><CatchTable columns={read} label="Sales" rows={months}
      {...(onRowPressed ? {onRowPressed} : {})} /></CatchViewport>);
    draw();
    const table = screen.getByRole("table", {name: "Sales"});
    expect(within(table).getByText("₹40k")).toBeTruthy();
    expect(within(table).getByText("₹52k")).toBeTruthy();
    cleanup();
    draw(() => undefined);
    expect(screen.queryByRole("table")).toBeNull();
  });
});
