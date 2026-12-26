import assert from "node:assert/strict";
import contract from "../../../design/website/routes.json" with {type: "json"};
import metadata from "../../src/content/meta.json" with {type: "json"};
import {brand} from "../../../packages/brand/index.mjs";

/** Stands in for a link, payment or sign-in token. Finding it in an answer means the server handled a credential. */
export const privateMarker = "private-page-check-marker";

const escaped = text => text.replace(/[&"]/gu, character => ({"&": "&amp;", '"': "&quot;"})[character]);

/** One address for each private page in the route contract, with the marker everywhere a credential can be. */
export const privateAddresses = contract.routes.filter(route => route.renderedBy === "private-page").map(route => {
  const {title, canonicalPath} = metadata.routes[route.metaKey];
  return {
    id: route.id,
    path: `${(route.path ?? route.pathPattern).replace(/:[^/]+/gu, privateMarker)}?token=${privateMarker}&payment=${privateMarker}`,
    title,
    canonical: `${brand.web.origin}${canonicalPath}`,
  };
});

/**
 * What every private address must answer, whoever serves it: a page that no
 * cache keeps, no search engine lists and no other site hears of, titled by
 * its kind alone, with nothing from the address in it.
 */
export function assertPrivateAnswer({id, path, title, canonical}, {status, headers, body}) {
  assert.equal(status, 200, path);
  assert.equal(headers.get("cache-control"), "private, no-store", `${id} must not be stored`);
  assert.equal(headers.get("x-robots-tag"), "noindex, nofollow", `${id} must stay out of search`);
  assert.equal(headers.get("referrer-policy"), "no-referrer", `${id} must not name itself to other sites`);
  assert.doesNotMatch(headers.get("x-middleware-rewrite") ?? "", /^https?:/u, `${id} must be answered by the server itself, not fetched over the network`);
  assert.ok(!body.includes(privateMarker), `${id} put part of its address in the page`);
  assert.ok(!JSON.stringify([...headers]).includes(privateMarker), `${id} put part of its address in a header`);
  assert.ok(body.includes(`<title>${escaped(title)}</title>`), `${id} must carry its own title`);
  assert.ok(body.includes(`rel="canonical" href="${canonical}"`), `${id} must carry its general address`);
  assert.ok(body.includes(`property="og:image" content="${brand.web.origin}/assets/og/`), `${id} must keep a fixed preview card`);
}

/** Asks for every private page, as a document and as Next's own page data, which must hold no more. */
export async function checkPrivatePages(origin, {fetchPage = fetch} = {}) {
  assert.ok(privateAddresses.length > 0, "The route contract must name the private pages");
  await Promise.all(privateAddresses.map(async (address) => {
    const response = await fetchPage(`${origin}${address.path}`, {redirect: "manual", signal: AbortSignal.timeout(15_000)});
    assertPrivateAnswer(address, {status: response.status, headers: response.headers, body: await response.text()});
    const data = await fetchPage(`${origin}${address.path}`, {headers: {RSC: "1"}, redirect: "manual", signal: AbortSignal.timeout(15_000)});
    assert.match(data.headers.get("cache-control") ?? "", /no-store/u, `${address.id} page data must not be stored`);
    assert.ok(!(await data.text()).includes(privateMarker), `${address.id} put part of its address in its page data`);
  }));
  return privateAddresses.map(({id}) => id);
}
