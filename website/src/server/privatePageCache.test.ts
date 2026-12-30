// @vitest-environment node
import {NextRequest} from "next/server";
import {describe, expect, it, vi} from "vitest";
vi.mock("server-only", () => ({}));
vi.mock("./publicEnvironment", () => ({validatePublicRuntimeEnvironment: () => undefined, productionIndexing: () => true}));
// A private address never reaches the public route resolver.
const resolvePublicRoute = vi.hoisted(() => vi.fn());
vi.mock("./publicRoute", () => ({resolvePublicRoute}));
import {brand} from "../content/brand";
import {proxy} from "../../proxy";
import {customDomainPage, privatePageIds, privatePageRewrite} from "../app/privatePages";
import {marketingRoutePaths} from "../app/routeRegistry";

const secret = "s3cret-link-token";

async function request(path: string, host: string = brand.web.domain) {
  return proxy(new NextRequest(`https://${host}${path}`, {headers: {host}}));
}
function expectPrivate(response: Response) {
  expect(response.headers.get("cache-control")).toBe("private, no-store");
  expect(response.headers.get("x-robots-tag")).toBe("noindex, nofollow");
  expect(response.headers.get("referrer-policy")).toBe("no-referrer");
  expect(JSON.stringify([...response.headers])).not.toContain(secret);
  expect(resolvePublicRoute).not.toHaveBeenCalled();
}

/**
 * CAT-252 keeps receipts, offers and links on private pages: a credential or
 * payment ID must never enter a shared cache, an index, a referrer or a render.
 */
describe("private addresses", () => {
  it.each(privatePageIds)("answers %s privately and passes on only its name", async (page) => {
    const path = marketingRoutePaths[page].replace(/:[^/]+/gu, secret);
    for (const address of [path, `${path.replace(/\/$/u, "")}/`, `${path}?payment=${secret}&grant=${secret}`]) {
      const response = await request(address);
      expectPrivate(response);
      const target = new URL(response.headers.get("x-middleware-rewrite") ?? "");
      expect([target.pathname.replace(/\/$/u, ""), target.search, target.hash]).toEqual([privatePageRewrite(page), "", ""]);
    }
  });

  it("answers a host the site does not own with the form-domain page, whatever the address", async () => {
    for (const path of ["/", `/f/${secret}/`, "/organizers/club/", `/events/x/?token=${secret}`]) {
      const response = await request(path, "forms.client.example");
      expectPrivate(response);
      const target = new URL(response.headers.get("x-middleware-rewrite") ?? "");
      const page = path.startsWith("/f/") ? "public_form" : customDomainPage;
      expect([target.pathname.replace(/\/$/u, ""), target.search]).toEqual([privatePageRewrite(page), ""]);
    }
  });

  // Behind Hosting, Next can send the rewrite back through the proxy as a new request.
  it("keeps the same headers when the rewrite returns as its own request", async () => {
    for (const page of privatePageIds) {
      const response = await request(privatePageRewrite(page), "internal.run.app");
      expectPrivate(response);
      expect(response.headers.get("x-middleware-rewrite")).toBeNull();
    }
  });
});
