// @vitest-environment node
import {renderToStaticMarkup} from "react-dom/server";
import {describe, expect, it} from "vitest";
import {marketingRoutePaths} from "../routeRegistry";
import {privatePageIds} from "../privatePages";
import {isCachedPublicPage} from "./publicPageCache";
import {NextPageHints, nextPageRules} from "./NextPageHints";

type Pattern = {test(input: string, base?: string): boolean};
const URLPattern = (globalThis as unknown as {URLPattern: new (path: string, base: string) => Pattern}).URLPattern;
const origin = "https://site.example";
const [rule] = nextPageRules.prefetch;
const [wanted, unwanted] = rule.where.and;
const matches = (patterns: readonly string[], path: string) => patterns.some((pattern) => new URLPattern(pattern, origin).test(path, origin));
const fetchedAhead = (path: string) => matches(wanted.href_matches, path) && !matches(unwanted.not.href_matches, path);

describe("next page hints", () => {
  it("fetches host, product and pricing pages when their link is touched or pointed at", () => {
    for (const path of ["/host/", "/host/start/", "/host/run-clubs/", "/product/the-room/", "/pricing/"]) expect(fetchedAhead(path), path).toBe(true);
    for (const path of ["/", "/privacy/", "/explore/"]) expect(fetchedAhead(path), path).toBe(false);
    expect(rule.eagerness).toBe("moderate");
  });

  it("never fetches a page a sign-in or a private link opens", () => {
    for (const id of privatePageIds) expect(fetchedAhead(marketingRoutePaths[id].replace(/:\w+\??/gu, "x")), id).toBe(false);
  });

  it("leaves the host page uncached: its founding places are read for each visit", () => {
    expect(isCachedPublicPage("host")).toBe(false);
    expect(isCachedPublicPage("playbook")).toBe(false);
  });

  it("is a rule the browser reads, not a script it runs", () => {
    const html = renderToStaticMarkup(<NextPageHints />);
    const opening = '<script type="speculationrules">';
    const closing = "</script>";
    expect(html.startsWith(opening) && html.endsWith(closing)).toBe(true);
    expect(JSON.parse(html.slice(opening.length, -closing.length))).toEqual(nextPageRules);
  });
});
