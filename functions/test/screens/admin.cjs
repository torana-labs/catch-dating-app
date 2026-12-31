"use strict";

// Admin, opened as staff: every route in Admin's own route table, every control
// on it, and every load made to fail once.
//
//   node functions/test/screens/admin.cjs --only=/safety --shots=/tmp/shots
//
// Needs FIRESTORE_EMULATOR_HOST and compiled Functions, as the Function sweep does.

module.exports = {sweepAdmin, unsampled, verdict};

const fs = require("node:fs");
const http = require("node:http");
const os = require("node:os");
const path = require("node:path");
const {idFor, PEOPLE} = require("../sweep/world.cjs");

const ROOT = path.resolve(__dirname, "../../..");
const ADMIN = path.join(ROOT, "admin");

/** A record to open for each kind of detail page. A new kind needs one here. */
const SAMPLE_IDS = {
  approvalId: [idFor("approvalId")],
  billId: [idFor("paymentId")],
  bookingId: [idFor("bookingId")],
  eventId: [idFor("eventId")],
  externalEventId: [idFor("eventId")],
  inboxItemId: [idFor("itemId")],
  moneyIssueId: [`payments:${idFor("paymentId")}`],
  nominationItemId: [idFor("itemId")],
  nominatorUid: [PEOPLE.guest],
  organizerId: [idFor("organizerId")],
  safetyActionId: [idFor("actionId")],
  salesDraftId: [idFor("draftId")],
  salesOrganizerId: [idFor("organizerId")],
  salesLeadId: [idFor("itemId")],
  salesTaskId: [idFor("taskId")],
  settingsPage: ["assistants", "intake"],
  supportConversationId: [idFor("conversationId")],
  targetPath: ["reports/report00000000000001"],
  teamMemberUid: [PEOPLE.host],
  termsOrganizerId: [idFor("organizerId")],
};

const TYPES = {".html": "text/html", ".js": "text/javascript", ".css": "text/css", ".svg": "image/svg+xml",
  ".json": "application/json", ".woff2": "font/woff2", ".png": "image/png", ".ico": "image/x-icon", ".webmanifest": "application/manifest+json"};

/** Serves the built app the way its host does: a file if there is one, else the app. */
function serve(directory) {
  const server = http.createServer((request, response) => {
    const {pathname} = new URL(request.url, "http://local");
    const file = path.join(directory, path.normalize(decodeURIComponent(pathname)));
    const found = file.startsWith(directory) && fs.existsSync(file) && fs.statSync(file).isFile();
    const served = found ? file : path.join(directory, "index.html");
    response.writeHead(200, {"content-type": TYPES[path.extname(served)] ?? "application/octet-stream"});
    fs.createReadStream(served).pipe(response);
  });
  return new Promise((resolve) => server.listen(0, "127.0.0.1", () =>
    resolve({origin: `http://127.0.0.1:${server.address().port}`, close: () => server.close()})));
}

/** The built Admin, its route table and its Firebase project. */
async function buildAdmin(directory) {
  Object.assign(process.env, {VITE_ADMIN_DATA_MODE: "live", VITE_ADMIN_VALIDATE_RESPONSES: "true"});
  const from = process.cwd();
  process.chdir(ADMIN);
  const vite = await import(require.resolve("vite", {paths: [ADMIN]}).replace(/index\.cjs$/u, "dist/node/index.js"));
  await vite.build({root: ADMIN, logLevel: "error", build: {outDir: directory, emptyOutDir: true}});
  const loader = await vite.createServer({root: ADMIN, logLevel: "error", server: {middlewareMode: true, hmr: false, ws: false}, appType: "custom"});
  const {adminRoutes} = await loader.ssrLoadModule("/src/app/adminRoutes.ts");
  const {matchRoutes} = await loader.ssrLoadModule("react-router");
  const {developmentFirebaseConfig: firebase} = await loader.ssrLoadModule("@catch/web-config/firebase");
  await loader.close();
  process.chdir(from);
  return {routes: adminRoutes.map((route) => route.path), firebase,
    patternOf: (pathname) => matchRoutes(adminRoutes, {pathname})?.at(-1)?.route.path ?? "*"};
}

const areaOf = (route) => route.split("/")[1] || "home";

/** Splits areas between shards, so a list and its detail pages stay together. */
function areasFor(routes, {shard, shards}) {
  const size = new Map();
  for (const route of routes) size.set(areaOf(route), (size.get(areaOf(route)) ?? 0) + 1);
  const loads = Array.from({length: shards}, () => ({total: 0, areas: new Set()}));
  for (const [area, count] of [...size].sort(([left, a], [right, b]) => b - a || (left < right ? -1 : 1))) {
    const lightest = loads.reduce((least, load) => load.total < least.total ? load : least);
    lightest.total += count;
    lightest.areas.add(area);
  }
  return loads[shard - 1].areas;
}

/**
 * @return {Promise<{rows: object[], unopened: string[]}>} What went wrong on
 *   each page, and the routes in this shard that no page was opened for.
 */
async function sweepAdmin({shard = 1, shards = 1, only = null, workers = 3, shots = null, press = true, fail = true} = {}) {
  const {openBackend} = require("./backend.cjs");
  const {walk} = require("./walk.cjs");
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "catch-admin-screens-"));
  const backend = await openBackend({shard: `admin-${shard}`});
  const admin = await buildAdmin(directory);
  const site = await serve(directory);
  const areas = areasFor(admin.routes, {shard, shards});
  const mine = admin.routes.filter((route) => only ? only.some((part) => route.includes(part)) : areas.has(areaOf(route)));
  const staff = backend.signedIn("staff", {project: admin.firebase.projectId, apiKey: admin.firebase.apiKey,
    claims: {admin: true, adminOwner: true, safetyReviewer: true, support: true}});

  const [draft] = backend.world.baseline.get("marketingOpsDashboards/current").bridge.contentDrafts;
  const samples = {...SAMPLE_IDS, draftId: [draft.id]};
  const targetsOf = (route) => {
    const param = /:(\w+)/u.exec(route)?.[1];
    const bare = route.replace(/\/\*$/u, "") || "/";
    if (!param) return [bare === "*" ? "/no-such-page" : bare];
    return (samples[param] ?? []).map((id) => bare.replace(`:${param}`, encodeURIComponent(id)));
  };
  const pages = mine.flatMap((pattern) => targetsOf(pattern).map((target) => ({target, pattern})));
  const inside = (href) => URL.canParse(href) && new URL(href).origin === site.origin;
  const visits = new Map();
  const follow = (href) => {
    if (!inside(href)) return null;
    const url = new URL(href);
    const pattern = admin.patternOf(url.pathname);
    if (!mine.includes(pattern) || pattern === "*") return null;
    // Two records of each kind, and two uses of each filter, are enough.
    const key = `${pattern}?${[...url.searchParams.keys()].sort().join("&")}`;
    const list = visits.get(key) ?? visits.set(key, new Set()).get(key);
    const target = url.pathname + url.search;
    if (list.size >= 2 && !list.has(target)) return null;
    list.add(target);
    return {target, pattern};
  };
  for (const {target} of pages) follow(site.origin + target);

  try {
    const rows = await walk({
      origin: site.origin, pages, follow, storage: [staff.storage],
      ready: (name) => document.body.innerText.includes(name), // eslint-disable-line no-undef
      readyWith: staff.displayName,
      dead: (href) => !URL.canParse(href) || inside(href) && admin.patternOf(new URL(href).pathname) === "*",
      answer: (name, payload) => backend.answer(name, "staff", payload),
      fulfil: (url) => /accounts:lookup$/u.test(url.pathname) ? {users: [staff.user]} : undefined,
    }, {workers, shots, press, fail});
    return {rows, unopened: mine.filter((route) => !rows.some(({pattern}) => pattern === route))};
  } finally {
    site.close();
    fs.rmSync(directory, {recursive: true, force: true});
  }
}

/** The ids in Admin's page addresses that have no sample here, read from the area files without starting Admin. */
function unsampled(areas = path.join(ADMIN, "src/app/areas")) {
  const source = fs.readdirSync(areas).filter((name) => name.endsWith(".ts")).map((name) => fs.readFileSync(path.join(areas, name), "utf8")).join("\n");
  const ids = [...source.matchAll(/["'`]\/[^"'`\s]*?:(\w+)/gu)].map(([, id]) => id);
  // A marketing draft is made while the check runs.
  return [...new Set(ids)].filter((id) => id !== "draftId" && !SAMPLE_IDS[id]).sort();
}

/** What is wrong and has not been judged right in reviewed.json, in plain words. */
function verdict({rows, unopened}, reviewed, samples = "SAMPLE_IDS (functions/test/screens/admin.cjs)") {
  const covers = (entry, {pattern}, {doing, what}) =>
    !entry.unopened && pattern.startsWith(entry.page) && what.startsWith(entry.what) && (!entry.doing || doing === entry.doing);
  const news = new Set();
  for (const row of rows) {
    for (const problem of row.problems) {
      if (reviewed.some((entry) => covers(entry, row, problem))) continue;
      news.add(`${row.target}, ${problem.doing}: ${problem.what}${problem.sent ? `\n    sent ${problem.sent}` : ""}`);
    }
  }
  for (const route of unopened.filter((page) => !reviewed.some((entry) => entry.unopened && entry.page === page))) news.add(`${route} was never opened: give its id a sample in ${samples}`);
  return [...news];
}

async function main() {
  const flags = Object.fromEntries(process.argv.slice(2).map((flag) => flag.replace(/^--/u, "").split("=")));
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error("Start the Firestore emulator and set FIRESTORE_EMULATOR_HOST.");
  const [shard, shards] = (flags.shard ?? "1/1").split("/").map(Number);
  if (flags.shots) fs.mkdirSync(flags.shots, {recursive: true});
  const report = await sweepAdmin({shard, shards, only: flags.only?.split(","), workers: Number(flags.workers ?? 3), shots: flags.shots,
    press: flags.press !== "off", fail: flags.fail !== "off"});
  if (flags.out) fs.writeFileSync(flags.out, JSON.stringify(report, null, 1));
  const news = verdict(report, JSON.parse(fs.readFileSync(path.join(__dirname, "reviewed.json"), "utf8")).admin);
  console.log(`${report.rows.length} Admin pages opened, ${news.length ? `${news.length} problems:` : "nothing wrong."}`);
  for (const line of news) console.log(`- ${line}`);
  if (news.length) console.log("See docs/testing/screen_sweep.md.");
  return news.length ? 1 : 0;
}

if (require.main === module) {
  main().then((code) => process.exit(code), (error) => {
    console.error(error);
    process.exit(1);
  });
}
