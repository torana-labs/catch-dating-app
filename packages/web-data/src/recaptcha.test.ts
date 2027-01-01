// @vitest-environment jsdom
import {afterEach, expect, it} from "vitest";
import {recaptchaSlot} from "./recaptcha";

afterEach(() => {document.body.innerHTML = "";});

it("gives each request its own element, so the first can still be alive when the second starts", () => {
  document.body.innerHTML = '<div id="slot"></div>';
  const first = recaptchaSlot("slot");
  const second = recaptchaSlot("slot");
  expect(first.element).not.toBe(second.element);
  expect(document.getElementById("slot")!.childElementCount).toBe(2);
  first.remove(); first.remove();
  expect(document.getElementById("slot")!.childElementCount).toBe(1);
  expect(second.element.isConnected).toBe(true);
});

it("fails when the page forgot the container", () => {
  expect(() => recaptchaSlot("missing")).toThrow(TypeError);
});
