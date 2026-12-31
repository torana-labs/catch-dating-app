import {expect, it} from "vitest";
import {bookingEmail} from "./bookingEmail";

it("sends an address as the server stores it, nothing for an empty box, and refuses what is not one", () => {
  expect(bookingEmail(" Asha@Example.test ")).toBe("asha@example.test");
  expect(bookingEmail("   ")).toBeUndefined();
  for (const typed of ["asha", "asha@example", "a sha@example.test", "asha@@example.test", "asha@example..test"]) {
    expect(bookingEmail(typed)).toBeNull();
  }
});
