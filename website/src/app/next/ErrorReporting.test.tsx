import {beforeEach, expect, it, vi} from "vitest";
import {privatePageIds} from "../privatePages";
import {marketingRoutePaths} from "../routeRegistry";

const startErrorReporting = vi.hoisted(() => vi.fn());
vi.mock("@catch/web-config/errorReporting", () => ({startErrorReporting}));

beforeEach(() => vi.resetModules());

async function openAt(path: string) {
  window.history.replaceState(null, "", path);
  await import("./ErrorReporting");
}

it.each(privatePageIds)("never starts on %s, whose address can be a credential", async (page) => {
  await openAt(marketingRoutePaths[page].replace(/:[^/]+/gu, "s3cret-link-token"));
  expect(startErrorReporting).not.toHaveBeenCalled();
});

it("starts on a public page and still refuses to report from a private one", async () => {
  await openAt("/host/");
  expect(startErrorReporting).toHaveBeenCalledTimes(1);
  const {isPrivatePath} = startErrorReporting.mock.calls[0][0];
  for (const path of ["/rsvp/token/", "/invite/token/", "/f/form/", "/join/run/", "/rehearse/run/", "/offer/", "/app/memberships/", "/membership/checkout/"]) {
    expect(isPrivatePath(path), path).toBe(true);
  }
  for (const path of ["/", "/host/", "/events/run/"]) expect(isPrivatePath(path), path).toBe(false);
});
