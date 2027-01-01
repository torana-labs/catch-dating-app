import {expect, it} from "vitest";
import {pinClock} from "./pinClock";

it("holds the clock however it is read, and puts it back", () => {
  const moment = Date.UTC(2020, 4, 6);
  const release = pinClock(moment)();
  expect(Date.now()).toBe(moment);
  expect(new Date().getTime()).toBe(moment);
  expect(new Date(0).getTime()).toBe(0);
  expect(new Date()).toBeInstanceOf(Date);
  expect(Date.UTC(2020, 4, 6)).toBe(moment);
  release();
  expect(Date.now()).toBeGreaterThan(moment);
  expect(new Date().getTime()).toBeGreaterThan(moment);
});
