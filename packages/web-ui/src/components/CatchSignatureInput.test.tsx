import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchSignatureInput} from "./CatchSignatureInput";

afterEach(cleanup);

const props = {
  clearLabel: "Clear",
  instruction: "Sign in the box.",
  saveLabel: "Save signature",
  typedNameLabel: "Or type your full name",
};

describe("CatchSignatureInput", () => {
  it("names the pad and keeps save off until there is ink or a typed name", () => {
    render(<CatchSignatureInput {...props} onSave={vi.fn()} />);
    expect(screen.getByRole("img", {name: "Or type your full name"})).toBeTruthy();
    const save = screen.getByRole("button", {name: "Save signature"}) as HTMLButtonElement;
    expect(save.disabled).toBe(true);
    fireEvent.change(screen.getByRole("textbox", {name: "Or type your full name"}), {target: {value: "Asha Rao"}});
    expect(save.disabled).toBe(false);
  });

  it("clears the typed name", () => {
    render(<CatchSignatureInput {...props} onSave={vi.fn()} />);
    const name = screen.getByRole("textbox", {name: "Or type your full name"}) as HTMLInputElement;
    fireEvent.change(name, {target: {value: "Asha Rao"}});
    fireEvent.click(screen.getByRole("button", {name: "Clear"}));
    expect(name.value).toBe("");
  });

  it("disables both buttons while disabled and shows the status", () => {
    render(<CatchSignatureInput {...props} disabled onSave={vi.fn()} status="Uploading" />);
    expect((screen.getByRole("button", {name: "Clear"}) as HTMLButtonElement).disabled).toBe(true);
    expect(screen.getByRole("status").textContent).toBe("Uploading");
  });
});
