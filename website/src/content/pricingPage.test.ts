import {describe, expect, it} from "vitest";
import {validatePlaybookPage, type PlaybookPageDocument, type PlaybookSectionOf} from "./playbook/playbookContract";
import {hostFeeExample, hostPricingFacts, hostPricingLines, pricingPageFeeExamples} from "./pricing";
import pricingPage from "./playbook/pages/product/pricing.json";

// The /pricing/ page's content (content/playbook/pages/product/pricing.json),
// written to the playbook content contract. The fee band, the cap and what the
// plan includes are custom sections whose figures the shared fee model works
// out in code; this test holds every figure the page's own words state to the
// same model, so /pricing/ agrees with /host/ and the calculator.

const page = pricingPage as unknown as PlaybookPageDocument;
const section = <T extends PlaybookPageDocument["sections"][number]["type"]>(type: T, id: string) =>
  page.sections.find((item) => item.type === type && item.id === id) as PlaybookSectionOf<T>;

function strings(value: unknown): string[] {
  if (typeof value === "string") return [value];
  if (Array.isArray(value)) return value.flatMap(strings);
  if (value !== null && typeof value === "object") return Object.values(value).flatMap(strings);
  return [];
}

describe("the /pricing/ page content", () => {
  it("meets the playbook content contract, as the pricing route's page", () => {
    expect(validatePlaybookPage(pricingPage)).toEqual([]);
    expect([page.id, page.route, page.header.variant, page.footer.variant]).toEqual(["pricing", "pricing", "host", "host"]);
    expect(page.meta.noindex).toBe(false); // approved for search by the owner, 19 Nov 2026
  });

  it("opens on the fee band with the calculator, then the cap and what is included, from the custom registry", () => {
    expect(page.sections.filter((item) => item.type === "custom").map((item) => [item.id, item.component, item.ground]))
      .toEqual([["fee", "pricingCalculator", "ink"], ["examples", "pricingExamples", "white"], ["cap", "pricingCap", "paper"],
        ["included", "pricingIncluded", "white"], ["compare", "hostCompare", "paper"],
        ["founding-places", "foundingPlaces", "white"], ["organizations", "pricingOrganisations", "white"]]);
    expect(page.sections[0].id).toBe("fee");
  });

  it("shows only figures the fee model works out", () => {
    const cap = section("custom", "cap");
    expect(cap.lead).toContain(`${hostPricingFacts.cap} in a month, which happens at ${hostPricingFacts.capReachedAt} of ticket sales`);
    // The worked examples are the fee model's own (pricingPageFeeExamples); the page carries only their header and foot.
    expect(JSON.stringify(section("custom", "examples"))).not.toMatch(/₹/u);
    expect(pricingPageFeeExamples.map(hostFeeExample).map((example) => example.value)).toEqual(
      ["₹0", "₹300 a session", "₹2,160 a dinner", "₹1,497 a night", "₹640 a session", "₹1,500 a class"]);
    expect(section("cta", "trial").title).toBe(`${hostPricingFacts.trialDays} days free. ${hostPricingFacts.foundingTrialDays} if you’re early.`);
    expect(section("custom", "organizations").lead).toContain(
      `Venues and companies pay the same ${hostPricingFacts.rate}, with the same ${hostPricingFacts.cap} monthly cap.`);
  });

  it("answers when hosts are paid, and GST in words that hold before and after registration", () => {
    const answers = new Map(section("faq", "faq").items.map((item) => [item.question, item.answer]));
    expect(answers.get("When do I get paid?")).toContain("Ticket money goes straight to your own Razorpay account");
    expect(hostPricingLines.money).toBe("Ticket money goes straight to your own Razorpay account. We never hold it.");
    const gst = answers.get("Is GST added to your fee?")!;
    expect(gst).toContain(`already inside the ${hostPricingFacts.rate} and the ${hostPricingFacts.cap} cap, never added on top`);
    expect(gst).toContain("WhatsApp messages we send for you cost extra");
    expect(gst).toContain("If GST applies");
    // Never as if GST were charged today, and never a line that registering would make false.
    expect(strings(pricingPage).join("\n")).not.toMatch(/includes? (?:18% )?GST|plus GST|GST is (?:added|included|charged)|not (?:GST )?registered/iu);
  });

  it("says a month, never per billing cycle (owner, 18 Nov 2026), and names no place count", () => {
    for (const text of strings(pricingPage)) {
      expect(text, text).not.toMatch(/billing cycle|\bcycle\b|of 50|places left/iu);
    }
  });

  it("links only the host landing, its start (aliased to the start band until /host/start/ ships) and the no-show calculator; the custom bands add WhatsApp and weddings", () => {
    const routes = new Set(JSON.stringify(pricingPage).match(/"route":\s*"[a-z_]+"/gu)?.map((match) => match.split("\"")[3]));
    expect([...routes].sort()).toEqual(["host", "host_start", "pricing", "tools_no_show_calculator"]);
  });
});
