import {expect, it, vi} from "vitest";
import {randomId} from "@catch/web-config/randomId";

const shape = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/u;

it("uses the browser's own ids, and makes the same kind where a browser has none", () => {
  expect(randomId()).toMatch(shape);
  const getRandomValues = vi.fn((bytes: Uint8Array) => globalThis.crypto.getRandomValues(bytes));
  const old = {getRandomValues} as unknown as Crypto;
  const made = new Set(Array.from({length: 200}, () => randomId({getRandomValues: old.getRandomValues})));
  expect(made.size).toBe(200);
  for (const id of made) expect(id).toMatch(shape);
  expect(getRandomValues).toHaveBeenCalledTimes(200);
});
