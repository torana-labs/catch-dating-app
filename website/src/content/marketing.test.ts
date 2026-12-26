import {describe, expect, it} from "vitest";
import {hostLandingCopy} from "./hostLanding";
import * as marketing from "./marketing";
import {discoveryPlaybookPages} from "./playbook/pages/discovery/index";
import {hostPlaybookPages} from "./playbook/pages/host/index";
import {productPlaybookPages} from "./playbook/pages/product/index";
import {resourcesPlaybookPages, shelvedResourcesPlaybookPages} from "./playbook/pages/resources/index";

// Every page people read, and the ones written but not switched on yet.
const pageIndex = {...discoveryPlaybookPages, ...hostPlaybookPages, ...productPlaybookPages,
  ...resourcesPlaybookPages, ...shelvedResourcesPlaybookPages};
const pages = Object.fromEntries(await Promise.all(
  Object.entries(pageIndex).map(async ([key, entry]) => [key, (await entry.load()).default] as const)));

// These fields are identifiers or destinations, not words rendered to visitors.
const machineFields = new Set(["id", "token", "activityToken", "href", "captureId"]);
const bannedSystemWording = /\b(?:aggregate[-\s]+safe|claim[-\s]+state|source[-\s]+ledger|projections?|mechanics?)\b/iu;

function publicProse(value: unknown, path = "marketing"): Array<{path: string; text: string}> {
  if (typeof value === "string") return [{path, text: value}];
  if (Array.isArray(value)) {
    return value.flatMap((item, index) => publicProse(item, `${path}[${index}]`));
  }
  if (value && typeof value === "object") {
    return Object.entries(value).flatMap(([key, item]) =>
      machineFields.has(key) ? [] : publicProse(item, `${path}.${key}`)
    );
  }
  return [];
}

function bannedPublicProse(value: unknown): string[] {
  return publicProse(value)
    .filter(({text}) => bannedSystemWording.test(text))
    .map(({path, text}) => `${path}: ${text}`);
}

describe("public marketing wording", () => {
  it("rejects banned system phrases in visitor-facing copy, including a seeded regression", () => {
    expect(bannedPublicProse({body: "Host reports stay aggregate-safe."})).toEqual([
      "marketing.body: Host reports stay aggregate-safe.",
    ]);
    expect(bannedPublicProse({facts: ["A SOURCE LEDGER is shown."]})).toEqual([
      "marketing.facts[0]: A SOURCE LEDGER is shown.",
    ]);
    expect(bannedPublicProse({id: "aggregate-safe", body: "Hosts see totals."})).toEqual([]);
  });

  it("keeps those phrases off every page", () => {
    expect(Object.keys(pages).length).toBeGreaterThan(30);
    expect(bannedPublicProse({marketing, hostLandingCopy, pages})).toEqual([]);
  });

  it("promises totals only wherever it says guests can privately name who they talked to", () => {
    const promises = publicProse({hostLandingCopy, pages}).filter(({text}) => /privately who they talked to/u.test(text));
    expect(promises.length).toBeGreaterThan(0);
    for (const {path, text} of promises) {
      expect(text, path).toMatch(/you see (?:only )?the totals/iu);
      expect(text, path).not.toMatch(/you (?:can )?see who/iu);
    }
  });
});
