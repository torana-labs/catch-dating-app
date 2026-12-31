import {brand} from "@catch/brand";
import {act, renderHook} from "@testing-library/react";
import {afterEach, expect, it, vi} from "vitest";
import {generatedOrganizerPage, organizerPageReadAt} from "../../../stories/fixtures/organizerPages";
import {useOwnDomainController} from "./useOwnDomainController";

const origin = "https://www.example-events.test";
const mainPage = `${brand.web.origin}${generatedOrganizerPage.path}`;

function open() {
  const leave = vi.fn();
  const {result} = renderHook(() => useOwnDomainController({open: leave, origin, page: generatedOrganizerPage, readAt: organizerPageReadAt}));
  return {leave, result};
}
const clipboard = (writeText: () => Promise<void>) =>
  Object.defineProperty(navigator, "clipboard", {configurable: true, value: {writeText}});

afterEach(() => {Reflect.deleteProperty(navigator, "clipboard");});

it("follows and reviews on the main site, where sign-in works", () => {
  const {leave, result} = open();
  result.current.follow.press();
  expect(leave).toHaveBeenLastCalledWith(`${mainPage}#follow`);
  result.current.review?.toggle();
  expect(leave).toHaveBeenLastCalledWith(`${mainPage}#reviews`);
  expect(result.current.review?.open).toBe(false);
});

it("shares this address in place, and says whether the link was copied", async () => {
  const {leave, result} = open();
  act(() => result.current.share.toggle());
  expect(result.current.share).toMatchObject({open: true, copyState: "idle", displayUrl: "www.example-events.test"});
  const writeText = vi.fn(async () => undefined);
  clipboard(writeText);
  await act(async () => result.current.share.copy());
  expect(writeText).toHaveBeenCalledWith(result.current.share.url);
  expect(new URL(result.current.share.url).origin).toBe(origin);
  expect(result.current.share.copyState).toBe("copied");
  clipboard(async () => {throw new Error("blocked");});
  await act(async () => result.current.share.copy());
  expect(result.current.share.copyState).toBe("failed");
  // Opening it again starts afresh.
  act(() => result.current.share.toggle());
  expect(result.current.share.copyState).toBe("idle");
  expect(leave).not.toHaveBeenCalled();
});
