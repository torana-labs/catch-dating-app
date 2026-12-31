import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {useState} from "react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchPhoneCodeStep, type CatchPhoneCodeStepProps} from "./CatchPhoneCodeStep";

afterEach(cleanup);

const copy = {phone: "Phone number", send: "Text me a code", code: "Six-digit code", verify: "Sign in", sentTo: "Phone",
  changeNumber: "Change", changeNumberLabel: "Change phone number", resend: "Resend code", resendIn: "Resend in {time}"};
const fieldCopy = {country: "Country code", search: "Search countries", noMatches: "No country matches", close: "Close",
  problems: {tooShort: "Too short.", tooLong: "Too long.", notMobile: "Not a mobile number."}};
const actions = () => ({onSend: vi.fn(), onVerify: vi.fn(), onResend: vi.fn(), onChangeNumber: vi.fn(),
  onPhoneChanged: vi.fn(), onCodeChanged: vi.fn()});
const base = {copy, fieldCopy, countryCode: "IN" as const, phone: "+919876543210", code: "", resendIn: 0, pending: false,
  recaptchaId: "slot"};

describe("CatchPhoneCodeStep", () => {
  it("asks for the number with the page's own fields around it, then sends once", () => {
    const does = actions();
    const {container} = render(<CatchPhoneCodeStep {...base} {...does} footer={<p>Terms</p>} leading={<p>Name</p>} step="phone"><p>Choices</p></CatchPhoneCodeStep>);
    for (const text of ["Name", "Choices", "Terms"]) expect(screen.getByText(text)).toBeTruthy();
    fireEvent.submit(container.querySelector("form")!);
    expect(does.onSend).toHaveBeenCalledOnce();
    expect(does.onVerify).not.toHaveBeenCalled();
  });

  it("checks a code once on Enter and once on the button", () => {
    const does = actions();
    const {container} = render(<CatchPhoneCodeStep {...base} {...does} code="482913" step="code" />);
    const input = screen.getByRole("textbox", {name: copy.code});
    expect(document.activeElement).toBe(input);
    expect(input.getAttribute("autocomplete")).toBe("one-time-code");
    // Enter in a text field presses the form's submit button in a browser; the field itself must not submit too.
    fireEvent.keyDown(input, {key: "Enter"});
    expect(does.onVerify).not.toHaveBeenCalled();
    fireEvent.submit(container.querySelector("form")!);
    expect(does.onVerify).toHaveBeenCalledOnce();
  });

  it("counts down to Resend, then offers it, with a way to change the number", () => {
    const does = actions();
    const {rerender} = render(<CatchPhoneCodeStep {...base} {...does} resendIn={28} step="code" />);
    expect(screen.getByText("Resend in 0:28")).toBeTruthy();
    expect(screen.queryByRole("button", {name: copy.resend})).toBeNull();
    rerender(<CatchPhoneCodeStep {...base} {...does} step="code" />);
    fireEvent.click(screen.getByRole("button", {name: copy.resend}));
    expect(does.onResend).toHaveBeenCalledOnce();
    fireEvent.click(screen.getByRole("button", {name: copy.changeNumberLabel}));
    expect(does.onChangeNumber).toHaveBeenCalledOnce();
    expect(does.onVerify).not.toHaveBeenCalled();
  });

  it("clears an error once the code is edited, and shows it again if the next try fails the same way", () => {
    const does = actions();
    function Page(props: Partial<CatchPhoneCodeStepProps>) {
      const [code, setCode] = useState("111111");
      return <CatchPhoneCodeStep {...base} {...does} code={code} onCodeChanged={setCode} error="Wrong code." step="code" {...props} />;
    }
    const {container} = render(<Page />);
    const input = screen.getByRole("textbox", {name: copy.code});
    expect(screen.getByRole("status").textContent).toBe("Wrong code.");
    expect(input.getAttribute("aria-invalid")).toBe("true");
    fireEvent.change(input, {target: {value: "2"}});
    expect(screen.getByRole("status").textContent).toBe("");
    expect(input.getAttribute("aria-invalid")).toBeNull();
    fireEvent.submit(container.querySelector("form")!);
    expect(screen.getByRole("status").textContent).toBe("Wrong code.");
  });

  it("does nothing while a request is in flight", () => {
    const does = actions();
    const {container} = render(<CatchPhoneCodeStep {...base} {...does} code="482913" pending step="code" />);
    fireEvent.submit(container.querySelector("form")!);
    fireEvent.click(screen.getByRole("button", {name: copy.resend}));
    fireEvent.click(screen.getByRole("button", {name: copy.changeNumberLabel}));
    for (const action of [does.onVerify, does.onResend, does.onChangeNumber]) expect(action).not.toHaveBeenCalled();
  });

  it("keeps one reCAPTCHA element through both halves, so Resend can use it", () => {
    const does = actions();
    const {rerender} = render(<CatchPhoneCodeStep {...base} {...does} step="phone" />);
    const slot = document.getElementById("slot");
    expect(slot).not.toBeNull();
    rerender(<CatchPhoneCodeStep {...base} {...does} step="code" />);
    expect(document.getElementById("slot")).toBe(slot);
  });
});
