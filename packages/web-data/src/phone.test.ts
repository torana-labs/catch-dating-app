import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {expect, it} from "vitest";
import {isPhoneCode, phoneCodeLength, phoneCodeResendSeconds} from "./phone";

it("waits as long as the apps before another code", () => {
  const motion = readFileSync(resolve(__dirname, "../../../packages/catch_tokens/lib/src/semantic/catch_motion.dart"), "utf8");
  expect(motion).toContain(`authOtpResendCooldown = Duration(seconds: ${phoneCodeResendSeconds})`);
});

it("takes six digits and nothing else as a code", () => {
  expect(isPhoneCode("1".repeat(phoneCodeLength))).toBe(true);
  for (const wrong of ["", "12345", "1234567", "12345a", " 123456"]) expect(isPhoneCode(wrong)).toBe(false);
});
