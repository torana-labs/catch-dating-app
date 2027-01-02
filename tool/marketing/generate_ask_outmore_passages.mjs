#!/usr/bin/env node
import fs from "node:fs/promises";
import path from "node:path";
import {fileURLToPath, pathToFileURL} from "node:url";

// Writes what askOutmore may answer from: the published pricing, product,
// host, weddings and help text, cut into passages that each name the page and
// band they come from. Functions can't read the website's content at run
// time, so askOutmore (functions/src/domain/sales/askOutmore) answers from
// this copy and links the passage it used.
//
//   node tool/marketing/generate_ask_outmore_passages.mjs          write the copy
//   node tool/marketing/generate_ask_outmore_passages.mjs --check  fail on drift
//
// Only what a visitor can read is here: a hidden section, a shelved page and
// the weddings page's made-up example are left out. So are the grievance
// officer's name and the postal address, which no answer needs.

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
export const OUTPUT_PATH = "functions/src/platform/generated/askOutmorePassages.ts";
const GENERATOR = "tool/marketing/generate_ask_outmore_passages.mjs";
const content = path.join(repoRoot, "website/src/content");
const load = (file) => import(pathToFileURL(path.join(repoRoot, "website/src", file)).href);

/** A band with only a headline over a calculator or a picture answers nothing. */
const MIN_TEXT = 70;
/** Longer text is split, so one band never crowds the others out of a question's budget. */
const MAX_TEXT = 900;

const words = (...parts) => parts.flat(Infinity).filter((part) => typeof part === "string" && part.trim()).map((part) => part.trim());
/** One sentence per part, so a title never runs into the text after it. */
const prose = (...parts) => words(parts).map((part) => /[.!?:…”]$/u.test(part) ? part : `${part}.`).join(" ").replace(/\s+/gu, " ");

function chunks(parts) {
  const out = [];
  for (const part of words(parts)) {
    const text = prose(part);
    if (out.length && out.at(-1).length + text.length < MAX_TEXT) out[out.length - 1] += ` ${text}`;
    else out.push(text.slice(0, MAX_TEXT * 2));
  }
  return out;
}

/** What a page's section says, by its type; the words around a form and the buttons are not answers. */
function sectionParts(section) {
  const items = section.items ?? [];
  switch (section.type) {
    case "tiles": return items.map((item) => prose(item.title, item.figure, item.figureNote, item.body, item.list, item.fix, item.then));
    case "tabs": return items.map((item) => prose(item.label, item.title, item.body, (item.list ?? []).map((row) => prose(row.title, row.body)), item.tips));
    case "checklist": return items.map((item) => prose(item.title, item.body));
    case "timeline": return section.steps.map((step) => prose(step.time, step.title, step.body));
    case "table": return section.rows.map((row) => prose(`${row.label}: ${row.cells.map((cell, index) =>
      `${section.columns[index]}: ${[cell.status, cell.text].filter(Boolean).join(", ")}`).join("; ")}`));
    case "article": return section.sections.map((part) => prose(part.stage?.title, part.stage?.lead, part.heading, part.paragraphs, part.list, part.tip));
    case "custom": return section.component === "pricingIncluded" ?
      [prose(`Included for every host: ${(section.labels ?? []).filter((label) => label.key !== "label").map((label) => label.text).join(", ")}`)] : [];
    default: return [section.body, section.ticks, (section.steps ?? []).map((step) => prose(step.title, step.body)),
      (section.groups ?? []).map((group) => prose(group.title, group.list)),
      // A card's lines finish its title: "You may not: expose private information; ...".
      (section.cards ?? []).map((card) => prose(`${card.title}: ${card.list.join("; ")}`)), section.note, section.foot,
      section.price ? prose(section.price, section.cap, section.trial) : null];
  }
}

export async function askOutmorePassages() {
  const {applyBrand, brand} = await load("content/brand.ts");
  const {livePlaybookPage} = await load("content/playbook/playbookContract.ts");
  const {playbookPathForContentKey} = await load("features/playbook/model/playbookRoutes.ts");
  const {hostPricingLines, hostFeeCalculatorCopy, hostFeeExample, pricingPageFeeExamples, hostPricing} = await load("content/pricing.ts");
  const {hostLandingCopy} = await load("content/hostLanding.ts");
  const {weddingsCopy} = await load("content/weddings.ts");
  const passages = [];
  const add = (page, anchor, heading, parts) => {
    for (const [index, text] of chunks(parts).entries()) {
      if (text.length < MIN_TEXT) continue;
      const base = `${page.path.replace(/^\/|\/$/gu, "").replace(/\//gu, ".")}.${anchor}`;
      passages.push({id: index ? `${base}.${index + 1}` : base, path: `${page.path}#${anchor}`, page: page.name, heading, text});
    }
  };

  for (const group of ["product", "host", "resources"]) {
    const index = await load(`content/playbook/pages/${group}/index.ts`);
    const pages = index[`${group}PlaybookPages`];
    for (const [key, entry] of Object.entries(pages)) {
      // The guest app's own page is for guests, and answers nothing a host asks.
      if (key === "app_notify") continue;
      const raw = JSON.parse(await fs.readFile(path.join(content, "playbook/pages", group, entry.file), "utf8"));
      const document = livePlaybookPage(applyBrand(raw));
      const page = {path: playbookPathForContentKey(key), name: document.header.breadcrumbs?.current ?? document.meta.title.split(" | ")[0]};
      for (const section of document.sections) {
        if (section.type === "faq") {
          for (const [at, item] of section.items.entries()) add(page, section.id, item.question, [[`${item.question} ${item.answer}`]]);
          continue;
        }
        if (section.type === "story" || section.type === "cards" || section.type === "screen") continue;
        const heading = section.title ?? section.kicker;
        if (heading) add(page, section.id, heading, [prose(section.kicker, section.title, section.lead), sectionParts(section)]);
      }
      if (key === "pricing") {
        add(page, "fee", "How the fee works", [hostPricingLines.body, "Free events stay free.", hostFeeCalculatorCopy.trial, hostFeeCalculatorCopy.gateway]);
        add(page, "examples", "What hosts like you pay", pricingPageFeeExamples.map((example) => {
          const {title, value, body} = hostFeeExample(example);
          return `${title}: the fee is ${value}. ${body}`;
        }));
        add(page, "trial", "Free days for a host another host referred",
          [`A host another host referred gets ${hostPricing.referralTrialDays} free days from their first event instead of ${hostPricing.trialDays}. Founding hosts keep their ${hostPricing.foundingTrialDays}.`]);
      }
    }
  }

  const host = {path: "/host/", name: "For hosts"};
  add(host, "top", hostLandingCopy.hero.title, [hostLandingCopy.hero.title, hostLandingCopy.hero.body, hostPricingLines.terms]);
  add(host, "ways", hostLandingCopy.ways.stagesTitle, hostLandingCopy.ways.stages.map((stage) => prose(stage.title, stage.body)));
  for (const item of hostLandingCopy.faq.items) add(host, "faq", item.title, [`${item.title} ${item.body}`]);
  add(host, "start", hostLandingCopy.start.title, [hostLandingCopy.start.body, hostLandingCopy.start.steps.map((step) => prose(step.title, step.body))]);

  const weddings = {path: "/weddings/", name: "Weddings"};
  const {pricing, pilot, faq, messages, team, hero} = weddingsCopy;
  add(weddings, "top", hero.title, [hero.title, hero.body, hero.note.replaceAll(" · ", ", ")]);
  add(weddings, "pricing", pricing.title, [pricing.title, pricing.body, `${pricing.includedTitle}: ${pricing.included.join("; ")}`, pricing.quote, pricing.atCost]);
  add(weddings, "pilot", pilot.title, [pilot.title, pilot.body, pilot.steps.map((step) => prose(step.title, step.body)), pilot.hosting]);
  add(weddings, "team", team.title, [team.title, team.body]);
  add(weddings, "messages", messages.title, [messages.title, messages.body]);
  for (const item of faq.items) add(weddings, "questions", item.title, [`${item.title} ${item.body}`]);

  const legal = applyBrand(JSON.parse(await fs.readFile(path.join(content, "legal.json"), "utf8")));
  for (const key of ["help", "refunds"]) {
    const document = legal.pages[key];
    for (const section of document.sections) {
      if (/operator and grievance/iu.test(section.heading)) continue;
      add({path: document.path, name: document.title}, "top", section.heading, [section.heading, section.paragraphs, section.bullets]);
    }
  }

  // The copy names the brand by its tokens, as the pages do; the reader fills them in.
  const tokens = [["support.email", brand.support.email], ["web.origin", brand.web.origin], ["web.domain", brand.web.domain],
    ["stores.hostAppName", brand.stores.hostAppName], ["name", brand.name]];
  const unbranded = (text) => tokens.reduce((out, [token, value]) => out.replaceAll(value, `{{brand.${token}}}`), text);

  // Bands share an anchor when each question in one is its own passage, so ids are numbered to stay unique.
  const seen = new Map();
  return passages.map((passage) => {
    const count = (seen.get(passage.id) ?? 0) + 1;
    seen.set(passage.id, count);
    // The help pages have no bands to jump to.
    return {...passage, page: unbranded(passage.page), heading: unbranded(passage.heading), text: unbranded(passage.text), id: count > 1 ? `${passage.id}-${count}` : passage.id, path: passage.path.replace(/#top$/u, "")};
  });
}

export async function askOutmorePassagesSource() {
  const passages = await askOutmorePassages();
  return `/* eslint-disable */
// GENERATED CODE - DO NOT MODIFY BY HAND.
// Regenerate with: node ${GENERATOR}

/** One published passage askOutmore may answer from, and the page and band it is on. */
export interface AskOutmorePassage {
  id: string;
  path: string;
  page: string;
  heading: string;
  text: string;
}

export const askOutmorePassages: readonly AskOutmorePassage[] = [
${passages.map((passage) => `  ${JSON.stringify(passage)},`).join("\n")}
];
`;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const target = path.join(repoRoot, OUTPUT_PATH);
  const source = await askOutmorePassagesSource();
  if (!process.argv.includes("--check")) {
    await fs.writeFile(target, source);
    console.log(`Wrote ${OUTPUT_PATH}.`);
  } else if (await fs.readFile(target, "utf8").catch(() => "") !== source) {
    console.error(`${OUTPUT_PATH} is behind the website's text. Run: node ${GENERATOR}`);
    process.exitCode = 1;
  } else console.log(`${OUTPUT_PATH} matches the website's text.`);
}
