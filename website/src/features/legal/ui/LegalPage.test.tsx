import {expect, it} from "vitest";
import {renderToStaticMarkup} from "react-dom/server";
import {publishedLegalContent} from "../../../content/legal";
import {LegalPage} from "./LegalPage";
import {brand} from "@catch/brand";

it.each([
  ["help", brand.support.email],
  ["terms", brand.support.email],
  ["contact", brand.support.email],
  ["refunds", brand.support.billingEmail],
  ["privacy", brand.support.privacyEmail],
  ["account_deletion", brand.support.privacyEmail],
] as const)("publishes one brand record address on %s, in the text and the contact card", (page, email) => {
  const markup = renderToStaticMarkup(<LegalPage page={publishedLegalContent.pages[page]}
    effectiveDate={publishedLegalContent.effectiveDate} />);
  expect(markup).toContain(`mailto:${email}`);
  const published = new Set(markup.match(/[a-z0-9._+-]+@[a-z0-9-]+(?:\.[a-z0-9-]+)+/giu));
  expect([...published]).toEqual([email]);
  expect(markup.split(email).length).toBeGreaterThan(3);
});

it("renders section links as navigable anchors", () => {
  const markup = renderToStaticMarkup(<LegalPage page={publishedLegalContent.pages.help}
    effectiveDate={publishedLegalContent.effectiveDate} />);
  expect(markup).toContain('href="/delete-account/"');
});

it("gives the privacy policy advertising section a stable anchor", () => {
  const markup = renderToStaticMarkup(<LegalPage page={publishedLegalContent.pages.privacy}
    effectiveDate={publishedLegalContent.effectiveDate} />);
  const anchor = "ads";
  expect(markup).toContain(`id="${anchor}"`);
  const section = markup.slice(markup.indexOf(`id="${anchor}"`));
  expect(section).toContain("Advertising partners.");
  expect(section).toContain("stop sending your data to advertising partners");
});
