#!/usr/bin/env node
// Moves events priced in the wrong currency to their market's currency
// (issue #3186, step 3). Installed Host builds stored INR on every event, so a
// Nepal event could carry INR. An event's market currency is the catalog
// currency of `eventMarketId ?? discoveryMarketId`, as
// functions/src/domain/events/eventMarketCurrency.ts reads it. Dry run by default.
//
// An event keeps its stored currency when it has money records (the
// eventHasMoneyRecords guard: counters, then one-row equality witnesses in
// the six commitment collections), or when the two currencies have different
// minor-unit exponents, because its stored amounts would then mean something
// else. eventPolicy holds amounts in minor units and no currency of its own,
// so `currency` is the only stored field that names it; triggers on events
// rebuild the public copy, guest entries and search records from it.
import path from "node:path";
import {createRequire} from "node:module";
import {fileURLToPath} from "node:url";
import {parseCommonArgs} from "../lib/cli_args.mjs";
import {isFirebaseProductionTarget, resolveFirebaseProjectId} from "../lib/firebase_project.mjs";
import {marketForIdOrAlias} from "../lib/location_markets.mjs";
import {currencyRecordsFromCatalog, readMarketCatalog} from "../lib/market_catalog.mjs";
import {withRunRecord} from "./lib/run_record.mjs";

const toolDir = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(toolDir, "../..");
const requireFromFunctions = createRequire(
  path.join(repoRoot, "functions/package.json")
);
const argOptions = {
  booleanFlags: ["--summary-only"],
  allowPositionals: false,
  customFieldCase: "camel",
};

/** Event counters that only move once a guest holds or has a place. */
export const MONEY_COUNTERS = Object.freeze(["bookedCount", "checkedInCount",
  "crossPathsPairHeldCount", "crossPathsPairConfirmedCount"]);

/** The commitment collections of functions/src/domain/events/progressiveSetup/commitments.ts. */
export const MONEY_RECORD_COLLECTIONS = Object.freeze(["eventAttendees",
  "eventAttendeeImports", "eventBookings", "eventWaitlistOffers",
  "organizerEventOffers", "guestPayments"]);

/** Events updated in one apply wave; each is its own transaction. */
const APPLY_CONCURRENCY = 10;

if (isMain()) {
  await main();
}

export async function main(argv = process.argv.slice(2)) {
  const args = parseCommonArgs(argv, argOptions);
  if (args.help) {
    printHelp();
    return;
  }

  const projectId = resolveFirebaseProjectId({env: args.env, project: args.project, defaultEnv: null});
  if (args.apply && isFirebaseProductionTarget({env: args.env, projectId}) && !args.allowProd) {
    throw new Error(
      "Refusing to repair event currencies in prod without --allow-prod. " +
      "Run a dry run first, then rerun with --apply --allow-prod."
    );
  }
  if (args.emulatorHost) {
    process.env.FIRESTORE_EMULATOR_HOST = args.emulatorHost;
  }

  const admin = requireFromFunctions("firebase-admin");
  admin.initializeApp({projectId});
  const db = admin.firestore();
  const plan = await buildEventMarketCurrencyPlan(db);

  if (args.json) {
    console.log(JSON.stringify(args.summaryOnly ?
      plan.summary.counts : plan.summary, null, 2));
  } else {
    printSummary(plan.summary, {summaryOnly: args.summaryOnly});
  }

  const status = statusLog(args);
  if (!args.apply) {
    status("\nDry run only. Re-run with --apply to write repairs.");
    return;
  }

  const {runId, counts} = await applyEventMarketCurrencyPlan(db, plan, {
    projectId,
    serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  });
  status(`\nApplied event currency repairs (run ${runId}): ` +
    `switched ${counts.switched}, skipped as changed ${counts.skippedChanged}, ` +
    `skipped for money records ${counts.skippedMoneyRecords}.`);
}

/**
 * Where the run's status lines go: stderr with --json, so stdout is the plan
 * alone and parses as JSON; stdout otherwise.
 */
export function statusLog(args, {out = console.log, err = console.error} = {}) {
  return args.json ? err : out;
}

/** Catalog minor-unit exponents, by currency code; null when unlisted. */
export function catalogMinorUnitExponent(catalog = readMarketCatalog()) {
  const exponents = new Map(currencyRecordsFromCatalog(catalog)
    .map((currency) => [currency.code, currency.minorUnitExponent]));
  return (code) => exponents.get(code) ?? null;
}

/**
 * The event's market, as eventMarketCurrency reads it: its own market wins,
 * then its discovery market. Null for an unknown market.
 * @param {object} event Event data.
 * @param {(value: unknown) => object|null} [marketFor] Market lookup.
 * @return {{marketId: string, currency: string}|null} The market.
 */
export function eventMarket(event, marketFor = marketForIdOrAlias) {
  const market = marketFor(event.eventMarketId ?? event.discoveryMarketId);
  return market ? {marketId: market.marketId, currency: market.currencyCode} :
    null;
}

/**
 * Classifies one event without reading anything else. Returns the decision
 * fields, and `candidate: true` when its stored currency should change.
 */
export function classifyEvent(event, {marketFor = marketForIdOrAlias,
  minorUnitExponent = catalogMinorUnitExponent()} = {}) {
  const stored = typeof event.currency === "string" && event.currency ?
    event.currency : null;
  if (!stored) return {outcome: "noStoredCurrency"};
  const market = eventMarket(event, marketFor);
  if (!market) return {outcome: "unknownMarket"};
  if (stored === market.currency) return {outcome: "alreadyRight"};
  const fromExponent = minorUnitExponent(stored);
  const toExponent = minorUnitExponent(market.currency);
  return {
    outcome: "candidate",
    marketId: market.marketId,
    fromCurrency: stored,
    toCurrency: market.currency,
    exponentsMatch: fromExponent !== null && fromExponent === toExponent,
    fromExponent,
    toExponent,
  };
}

/**
 * Why an event has money records, or null when it has none: the first money
 * counter above 0, else the first commitment collection with a row for it.
 * Each read is an equality on eventId limited to one row; `get` reads through
 * a transaction when the caller passes one.
 */
export async function moneyRecordReason(db, eventId, event,
  get = (query) => query.get()) {
  const counter = MONEY_COUNTERS.find((key) =>
    typeof event[key] === "number" && event[key] > 0);
  if (counter) return counter;
  const witnesses = await Promise.all(MONEY_RECORD_COLLECTIONS.map(
    (collection) => get(db.collection(collection)
      .where("eventId", "==", eventId).limit(1))));
  const index = witnesses.findIndex((witness) => !witness.empty);
  return index === -1 ? null : MONEY_RECORD_COLLECTIONS[index];
}

/**
 * Scans every event and plans its currency repair. Reads only; event ids,
 * market ids and currency codes are all it reports.
 */
export async function buildEventMarketCurrencyPlan(db, options = {}) {
  const classifyOptions = {
    marketFor: options.marketFor ?? marketForIdOrAlias,
    minorUnitExponent: options.minorUnitExponent ?? catalogMinorUnitExponent(),
  };
  const eventsSnap = await db.collection("events").get();
  const counts = {
    eventsScanned: eventsSnap.size,
    alreadyRight: 0,
    noStoredCurrency: 0,
    unknownMarket: 0,
    wouldSwitch: 0,
    keptForMoneyRecords: 0,
    keptForExponentMismatch: 0,
  };
  const switches = [];
  const keptForMoneyRecords = [];
  const keptForExponentMismatch = [];

  for (const eventDoc of eventsSnap.docs) {
    const event = eventDoc.data();
    const decision = classifyEvent(event, classifyOptions);
    if (decision.outcome !== "candidate") {
      counts[decision.outcome] += 1;
      continue;
    }
    const entry = {
      eventId: eventDoc.id,
      marketId: decision.marketId,
      fromCurrency: decision.fromCurrency,
      toCurrency: decision.toCurrency,
    };
    const reason = await moneyRecordReason(db, eventDoc.id, event);
    if (reason) {
      counts.keptForMoneyRecords += 1;
      keptForMoneyRecords.push({...entry, reason});
    } else if (!decision.exponentsMatch) {
      counts.keptForExponentMismatch += 1;
      keptForExponentMismatch.push({...entry,
        fromExponent: decision.fromExponent, toExponent: decision.toExponent});
    } else {
      counts.wouldSwitch += 1;
      switches.push(entry);
    }
  }

  return {
    switches,
    classifyOptions,
    summary: {counts, switches, keptForMoneyRecords, keptForExponentMismatch},
  };
}

/**
 * Applies the planned switches. Each event is one transaction that re-reads
 * it, re-classifies it and re-checks the money guard, then updates only
 * `currency` and `updatedAt`. An event whose currency or market changed, or
 * that gained money records, is skipped. The run leaves a dataToolRuns record.
 */
export function applyEventMarketCurrencyPlan(db, plan, {
  projectId,
  serverTimestamp,
  commit,
  now,
} = {}) {
  const classifyOptions = plan.classifyOptions ?? {};
  return withRunRecord(db, {
    tool: import.meta.url,
    scope: "events.currency to market currency (#3186)",
    projectId,
    ...(commit ? {commit} : {}),
    ...(now ? {now} : {}),
  }, async ({counts}) => {
    Object.assign(counts, {planned: plan.switches.length, switched: 0,
      skippedChanged: 0, skippedMoneyRecords: 0});
    for (let i = 0; i < plan.switches.length; i += APPLY_CONCURRENCY) {
      const wave = plan.switches.slice(i, i + APPLY_CONCURRENCY);
      const outcomes = await Promise.all(wave.map((entry) =>
        applyOneSwitch(db, entry, {classifyOptions, serverTimestamp})));
      for (const outcome of outcomes) counts[outcome] += 1;
    }
  });
}

async function applyOneSwitch(db, entry, {classifyOptions, serverTimestamp}) {
  const ref = db.collection("events").doc(entry.eventId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return "skippedChanged";
    const event = snap.data();
    const decision = classifyEvent(event, classifyOptions);
    if (decision.outcome !== "candidate" || !decision.exponentsMatch ||
        decision.marketId !== entry.marketId ||
        decision.fromCurrency !== entry.fromCurrency ||
        decision.toCurrency !== entry.toCurrency) {
      return "skippedChanged";
    }
    if (await moneyRecordReason(db, entry.eventId, event,
      (query) => tx.get(query))) {
      return "skippedMoneyRecords";
    }
    tx.update(ref, {
      currency: entry.toCurrency,
      updatedAt: serverTimestamp ? serverTimestamp() : new Date(),
    });
    return "switched";
  });
}

function printHelp() {
  console.log(`Usage: node tool/data/repair_event_market_currency.mjs [options]

Moves events whose stored currency differs from their market's currency
(markets catalog, eventMarketId then discoveryMarketId) to the market
currency. Events with money records, or whose two currencies have different
minor-unit exponents, keep their currency and are listed. Dry run by default.

Options:
  --apply                 Write repairs. Default is dry-run.
  --allow-prod            Required with --apply against prod.
  --json                  Print summary as JSON.
  --summary-only          Print only the counts.
  --env <dev|prod>        Resolve project id from .firebaserc.
  --project <id>          Firebase project id.
  --emulator              Use Firestore emulator at 127.0.0.1:8080.
  --emulator-host <host>  Use a custom Firestore emulator host.
  -h, --help              Show this help.
`);
}

function printSummary(summary, {summaryOnly = false} = {}) {
  const {counts} = summary;
  console.log("Event market currency repair plan");
  console.log(`Events scanned: ${counts.eventsScanned}`);
  console.log(`Already in market currency: ${counts.alreadyRight}`);
  console.log(`No stored currency (readers use the market): ${counts.noStoredCurrency}`);
  console.log(`Unknown market: ${counts.unknownMarket}`);
  console.log(`Would switch: ${counts.wouldSwitch}`);
  console.log(`Kept for money records: ${counts.keptForMoneyRecords}`);
  console.log(`Kept for exponent mismatch: ${counts.keptForExponentMismatch}`);
  if (summaryOnly) return;

  printList("Would switch", summary.switches, () => "");
  printList("Kept for money records", summary.keptForMoneyRecords,
    (entry) => ` (${entry.reason})`);
  printList("Kept for exponent mismatch", summary.keptForExponentMismatch,
    (entry) => ` (exponents ${entry.fromExponent} vs ${entry.toExponent})`);
}

function printList(title, entries, suffix) {
  if (entries.length === 0) return;
  console.log(`\n${title}:`);
  for (const entry of entries.slice(0, 200)) {
    console.log(`- events/${entry.eventId} [${entry.marketId}]: ` +
      `${entry.fromCurrency} -> ${entry.toCurrency}${suffix(entry)}`);
  }
  if (entries.length > 200) console.log(`... ${entries.length - 200} more`);
}

function isMain() {
  return process.argv[1] &&
    path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
}
