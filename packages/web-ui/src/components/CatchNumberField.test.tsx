import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {useState} from "react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchControlField} from "./CatchControlField";
import {CatchDateField} from "./CatchDateField";
import {CatchDurationField, durationText} from "./CatchDurationField";
import {CatchMoneyField} from "./CatchMoneyField";
import {CatchMomentField} from "./CatchMomentField";
import {CatchNumberField} from "./CatchNumberField";
import {CatchTimeField} from "./CatchTimeField";
import {typeNumber} from "./catchNumberText";

const rupee = {symbol: "₹", decimals: 2, lakhs: true};
afterEach(cleanup);
const box = (name: string) => screen.getByLabelText(name) as HTMLInputElement;
const type = (name: string, text: string) => fireEvent.change(box(name), {target: {value: text}});

describe("CatchNumberField", () => {
  function Distance({heard}: {heard: (value: number | null) => void}) {
    const [value, setValue] = useState<number | null>(5);
    return <><CatchNumberField decimals={1} label="Distance" onChanged={(next) => {heard(next); setValue(next);}} unit="km" value={value} />
      <button onClick={() => setValue(21.1)} type="button">Half marathon</button></>;
  }

  it("reports numbers, keeps half-typed text and refuses letters", () => {
    const heard = vi.fn();
    render(<Distance heard={heard} />);
    type("Distance", "5.");
    expect(box("Distance").value).toBe("5.");
    expect(heard).not.toHaveBeenCalled();
    type("Distance", "5.5");
    expect(heard).toHaveBeenLastCalledWith(5.5);
    type("Distance", "5.55");
    type("Distance", "abc");
    expect(box("Distance").value).toBe("5.5");
    type("Distance", "");
    expect(heard).toHaveBeenLastCalledWith(null);
    fireEvent.click(screen.getByText("Half marathon"));
    expect(box("Distance").value).toBe("21.1");
  });

  it("locks without a listener and says the page's complaint", () => {
    render(<CatchNumberField error="Up to 50." label="Places" onChanged={null} value={60} />);
    expect(box("Places").disabled).toBe(true);
    expect(screen.getByRole("alert").textContent).toBe("Up to 50.");
  });
});

describe("CatchMoneyField", () => {
  it("counts the smallest coin and groups the digits", () => {
    const heard = vi.fn();
    const {rerender} = render(<CatchMoneyField amount={14800000} currency={rupee} label="Price" onChanged={heard} />);
    expect(box("Price").value).toBe("1,48,000");
    type("Price", "1,48,000.5");
    expect(heard).toHaveBeenLastCalledWith(14800050);
    rerender(<CatchMoneyField amount={49950} currency={rupee} label="Price" onChanged={heard} />);
    expect(box("Price").value).toBe("499.50");
    rerender(<CatchMoneyField amount={123456700} currency={{...rupee, lakhs: false}} label="Price" onChanged={heard} />);
    expect(box("Price").value).toBe("1,234,567");
  });

  it("keeps the caret at its digit, and lets a comma be deleted", () => {
    const shape = {decimals: 2, signed: false, currency: rupee};
    expect(typeNumber("1,480", "1,4880", 4, shape)).toEqual({text: "14,880", caret: 4});
    expect(typeNumber("1,480", "1480", 1, shape)).toEqual({text: "480", caret: 0});
    expect(typeNumber("1,480", "1,4x80", 4, shape)).toEqual({text: "1,480", caret: 3});
  });
});

describe("day and time fields", () => {
  it("say a day, a time, or nothing", () => {
    const heard = vi.fn();
    render(<><CatchDateField label="Day" last="2027-12-31" onChanged={heard} value="2027-01-31" /><CatchTimeField label="Time" onChanged={heard} value={null} /></>);
    expect(box("Day")).toMatchObject({type: "date", value: "2027-01-31", max: "2027-12-31"});
    type("Time", "18:30");
    expect(heard).toHaveBeenLastCalledWith("18:30");
    type("Day", "");
    expect(heard).toHaveBeenLastCalledWith(null);
  });

  it("hands over the moment for what the reader's clock shows", () => {
    const heard = vi.fn();
    const at = new Date(2027, 0, 31, 18, 30);
    render(<CatchMomentField label="Ends" onChanged={heard} value={at.toISOString()} />);
    expect(box("Ends").value).toBe("2027-01-31T18:30");
    type("Ends", "2027-02-01T09:05");
    expect(heard).toHaveBeenLastCalledWith(new Date(2027, 1, 1, 9, 5).toISOString());
  });
});

describe("CatchDurationField", () => {
  it("says a length as people do, in the apps' words", () => {
    expect([15, 60, 90, 120, 195, 1440, 2880, 0].map(durationText))
      .toEqual(["15 min", "1 hour", "90 min", "2 hours", "3 h 15 min", "1 day", "2 days", "0 min"]);
  });

  it("keeps a saved length among its steps, names no time at all, and hears minutes", () => {
    const heard: number[] = [];
    render(<CatchDurationField label="Time between" minutes={50} onChanged={(minutes) => heard.push(minutes)} steps={[30, 60]} zero="None" />);
    const box = screen.getByLabelText<HTMLSelectElement>("Time between");
    expect([...box.options].map((option) => option.text)).toEqual(["None", "30 min", "50 min", "1 hour"]);
    fireEvent.change(box, {target: {value: "60"}});
    expect(heard).toEqual([60]);
  });
});

it("names a control by its label, and swaps its help for an error", () => {
  const {rerender} = render(<CatchControlField help="Pick one." label="Day" optional value="Sun">{(id) => <div aria-labelledby={id} role="group" />}</CatchControlField>);
  expect(screen.getByRole("group", {name: "Day"})).toBeTruthy();
  expect(screen.getByText("Optional")).toBeTruthy();
  rerender(<CatchControlField error="Pick a day." help="Pick one." label="Day"><div /></CatchControlField>);
  expect(screen.getByRole("alert").textContent).toBe("Pick a day.");
  expect(screen.queryByText("Pick one.")).toBeNull();
});
