import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchPageTabBar} from "./CatchPageTabBar";

afterEach(cleanup);

describe("CatchPageTabBar", () => {
  it("marks the chosen view and reports the next one with its count", () => {
    const onChanged = vi.fn();
    render(
      <CatchPageTabBar
        selected="bills"
        options={[{value: "bills", label: "Bills", count: 4}, {value: "bookings", label: "Bookings"}, {value: "refunds", label: "Refunds", count: 1}]}
        label="Money"
        onChanged={onChanged}
      />,
    );
    expect(screen.getByRole("tablist", {name: "Money"})).toBeTruthy();
    expect(screen.getByRole("tab", {name: "Bills 4"}).getAttribute("aria-selected")).toBe("true");
    fireEvent.click(screen.getByRole("tab", {name: "Refunds 1"}));
    expect(onChanged).toHaveBeenCalledWith("refunds");
  });

  it("renders views that open other screens as links and slides one pill when filled", () => {
    const onChanged = vi.fn();
    const {container} = render(
      <CatchPageTabBar selected="overview" fill options={[{value: "overview", label: "Overview"}, {value: "events", label: "Events", href: "/organizers/moonmoth/events"}]} label="Organizer" onChanged={onChanged} />,
    );
    const link = screen.getByRole("tab", {name: "Events"});
    expect(link.getAttribute("href")).toBe("/organizers/moonmoth/events");
    expect(fireEvent.click(link)).toBe(false);
    expect(onChanged).toHaveBeenCalledWith("events");
    expect(container.querySelector("[aria-hidden='true']")).not.toBeNull();
  });

  it("answers a question: nothing is on until someone picks, and the arrows only move", () => {
    const onChanged = vi.fn();
    const options = [{value: "relaxed", label: "Relaxed"}, {value: "brisk", label: "Brisk"}];
    const {rerender} = render(<CatchPageTabBar answer label="Pace" onChanged={onChanged} options={options} selected={null} />);
    expect(screen.getByRole("radiogroup", {name: "Pace"})).toBeTruthy();
    expect(screen.queryByRole("radio", {checked: true})).toBeNull();
    fireEvent.click(screen.getByRole("radio", {name: "Relaxed"}));
    expect(onChanged).toHaveBeenLastCalledWith("relaxed");
    rerender(<CatchPageTabBar answer label="Pace" onChanged={onChanged} options={options} selected="relaxed" />);
    expect(screen.getByRole("radio", {checked: true}).textContent).toBe("Relaxed");
    expect(screen.getByRole("radio", {name: "Brisk"}).tabIndex).toBe(-1);
    const relaxed = screen.getByRole("radio", {name: "Relaxed"});
    relaxed.focus();
    expect(fireEvent.keyDown(relaxed, {key: "ArrowLeft", altKey: true})).toBe(true);
    expect(document.activeElement).toBe(relaxed);
    fireEvent.keyDown(relaxed, {key: "ArrowRight"});
    expect(document.activeElement).toBe(screen.getByRole("radio", {name: "Brisk"}));
    expect(onChanged).toHaveBeenCalledOnce();
  });

  it("wraps on a phone only when asked", () => {
    const options = [{value: "a", label: "A"}, {value: "b", label: "B"}];
    const {rerender} = render(<CatchPageTabBar label="Views" options={options} selected="a" />);
    expect(screen.getByRole("tablist").hasAttribute("data-wrap")).toBe(false);
    rerender(<CatchPageTabBar label="Views" options={options} selected="a" wrap />);
    expect(screen.getByRole("tablist").hasAttribute("data-wrap")).toBe(true);
  });

  it("locks an answer while it is saved", () => {
    const changed = vi.fn();
    render(<CatchPageTabBar answer disabled label="Kind" onChanged={changed} options={[{label: "Passport", value: "a"}, {label: "Licence", value: "b"}]} selected="a" />);
    const other = screen.getByRole("radio", {name: "Licence"}) as HTMLButtonElement;
    expect(other.disabled).toBe(true);
    fireEvent.click(other);
    expect(changed).not.toHaveBeenCalled();
  });
});
