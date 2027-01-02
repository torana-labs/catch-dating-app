"use strict";

// Opens every page of the website against the practice world, uses it the way
// a visitor would, and reports what is wrong with it. The site's own server
// runs too, reading the practice records. See docs/testing/screen_sweep.md.
//
//   node functions/test/screens/buildWebsite.cjs
//   FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 node functions/test/screens/website.cjs
//     [--shard=1/4] [--only=/host] [--out=file.json] [--shots=folder] [--workers=3]

module.exports = {sweepWebsite};

const {execFileSync, spawn} = require("node:child_process");
const fs = require("node:fs");
const net = require("node:net");
const path = require("node:path");
const {idFor} = require("../sweep/world.cjs");
const {verdict} = require("./admin.cjs");
const {PROJECT} = require("./buildWebsite.cjs");
const {serveDatabase} = require("./database.cjs");

const ROOT = path.resolve(__dirname, "../../..");
const FUNCTIONS = path.join(ROOT, "functions");
const WEBSITE = path.join(ROOT, "website");
const organizerId = idFor("organizerId");
const eventId = idFor("eventId");

/** Pages that are about whoever is signed in; every other page is public. */
const SIGNED_IN = {
  "/account/": "guest", "/app/memberships/": "guest", "/membership/checkout/": "guest", "/booking/:eventId/": "guest", "/offer/": "guest",
  "/host/billing/": "owner", "/host/agents/": "owner", "/host/events/review/": "owner", "/agents/connect/": "owner",
  "/judge/:eventId/": "staff",
};

/**
 * Google's visitor check, which only ever says yes here. Firebase waits 30
 * seconds for the callback it names in the script's address.
 */
const VISITOR_CHECK = `window.grecaptcha = {render: () => 0, reset: () => {}, execute: async () => "sample", getResponse: () => "sample",
  enterprise: {ready: (then) => then(), render: () => 0, execute: async () => "sample"}};
window[new URL(document.currentScript.src).searchParams.get("onload")]?.();`;

const freePort = () => new Promise((resolve) => {
  const server = net.createServer().listen(0, "127.0.0.1", () => {
    const {port} = server.address();
    server.close(() => resolve(port));
  });
});

/** Builds the public pages from the practice records, as the triggers would. */
function buildPublicPages(project) {
  const run = (args) => execFileSync(process.execPath, args, {cwd: FUNCTIONS, stdio: ["ignore", "ignore", "inherit"], env: process.env});
  run(["scripts/backfill-public-pages.cjs", "--project", project, "--apply"]);
  run(["-e", `require("firebase-admin/app").initializeApp({projectId: ${JSON.stringify(project)}});
    require("./lib/surfaces/website/cityPlans/rebuild.js").rebuildCities(require("firebase-admin/firestore").getFirestore())
      .then(({failed}) => { if (failed.length) throw new Error("City rebuild failed: " + failed.join(", ")); });`]);
}

/** Runs the built site, which may talk only to the emulator. */
async function serveSite(project) {
  const {loopbackServer, prepareStandalone} = await import(path.join(WEBSITE, "scripts/next/prepareStandalone.mjs"));
  const runtime = await prepareStandalone(WEBSITE);
  const port = await freePort();
  const child = spawn(process.execPath, [...loopbackServer.args, "--require", path.join(__dirname, "offline.cjs"), path.join(runtime, "server.js")], {
    stdio: ["ignore", "ignore", "pipe"],
    env: {PATH: process.env.PATH, HOME: process.env.HOME, NODE_ENV: "production", ...loopbackServer.env, PORT: String(port), CATCH_WEBSITE_STAGE: "preview", METADATA_SERVER_DETECTION: "none",
      CATCH_PUBLIC_FIRESTORE_PROJECT: project, FIRESTORE_EMULATOR_HOST: process.env.FIRESTORE_EMULATOR_HOST}});
  const said = [];
  child.stderr.on("data", (chunk) => said.push(String(chunk)));
  const origin = `http://127.0.0.1:${port}`;
  for (let tries = 0; ; tries += 1) {
    if (await fetch(`${origin}/privacy/`).then(({ok}) => ok, () => false)) break;
    if (tries === 60) throw new Error(`The website did not start: ${said.join("").slice(-2000)}`);
    await new Promise((resolve) => setTimeout(resolve, 500));
  }
  return {origin, said, close: () => child.kill()};
}

/** Every route of the site, as {pattern, matches}. */
function routeTable() {
  const {routes} = JSON.parse(fs.readFileSync(path.join(ROOT, "design/website/routes.json"), "utf8"));
  const patterns = routes.flatMap((route) => route.path ?? route.pathPattern ?? route.pathPatterns)
    .filter((pattern) => pattern.startsWith("/") && pattern !== "/404/");
  return patterns.map((pattern) => ({pattern, exact: !pattern.includes(":"),
    matches: new RegExp(`^${pattern.replace(/\/$/u, "").replace(/:\w+/gu, "[^/]+")}/?$`, "u")}))
    .sort((left, right) => Number(right.exact) - Number(left.exact));
}

/** Where each link leads, by the call that hands it out or first opens it. */
const LINKS = {
  issueProgramHouseholdRsvpLink: ({token}) => ({"/rsvp/:householdToken/": `/rsvp/${token}/`,
    "/itinerary/:householdToken/": `/itinerary/${token}/`, "/ids/:householdToken/": `/ids/${token}/`}),
  issueProgramWebLink: ({token}, {kind}) => ({hotelHandover: {"/hotel/:linkToken/": `/hotel/${token}/`},
    hamperPorter: {"/hampers/:linkToken/": `/hampers/${token}/`}, family: {"/family/:linkToken/": `/family/${token}/`},
    driverTrip: {"/trip/:linkToken/": `/trip/${token}/`}, vendorRunSheet: {"/runsheet/:linkToken/": `/runsheet/${token}/`}})[kind],
  createEventInviteLink: ({inviteToken}) => ({"/invite/:inviteToken/": `/invite/${inviteToken}/`}),
  getPublicOrganizerForm: (form, {publicFormId}) => ({"/f/:publicFormId/": `/f/${publicFormId}/`}),
  claimEventRuntimeAccess: (access, {publicRuntimeId}) => ({"/join/:publicRuntimeId/": `/join/${publicRuntimeId}/`}),
  getEventRehearsalGuestBootstrap: (phone, {publicRehearsalId}) => ({"/rehearse/:publicRehearsalId/": `/rehearse/${publicRehearsalId}/`}),
  getEventAssistanceGuestView: (view, {linkId, secret}) => ({"/event-update/:linkId/": `/event-update/${linkId}/#${secret}`}),
  manageEventOfferCheckout: (offer, {action, token}) => action === "claim" ? {"/offer/": `/offer/#${token}`} : {},
  getEventScreen: (screen, {eventId, token}) => ({"/screen/:eventId/:token/": `/screen/${eventId}/${token}/`}),
  grantEventStaff: (grant, {eventId, role}) => role === "judge" ? {"/judge/:eventId/": `/judge/${eventId}/`} : {},
  adminIssueSalesDemoInvitation: ({invitationId, grantToken}) => ({"/demo/:invitationId/": `/demo/${invitationId}/#${grantToken}`}),
  bookWalkthrough: ({bookingId}, {manageToken}) => ({"/start/walkthrough/manage/": `/start/walkthrough/manage/?booking=${bookingId}#t=${manageToken}`}),
};

/** One address for each kind of page that needs a record or a link of its own. */
async function samplesFrom({world, stage}, links) {
  const pageOf = async (collection, id) => (await stage.db.doc(`${collection}/${id}`).get()).data()?.path;
  const organizerPage = await pageOf("organizerPublicPage", organizerId);
  const pages = (await stage.db.collection("organizerPublicPage").get()).docs.map((page) => page.data().path);
  return {
    "/organizers/:citySlug/:slug/": organizerPage,
    "/organizers/:slug/": pages.find((at) => at.split("/").length === 4),
    "/:city/:format/": "/mumbai/run-clubs/",
    "/events/:eventId/": `/events/${eventId}/`,
    "/booking/:eventId/": `/booking/${eventId}/`,
    "/claim/:listing/": `/claim/${world.baseline.get(`organizers/${organizerId}`).publicPage?.slug ?? organizerId}/`,
    ...links,
  };
}

async function sweepWebsite({shard = 1, shards = 1, only = null, workers = 3, shots = null, press = true, fail = true, log = false} = {}) {
  const {loadRules, openBackend} = require("./backend.cjs");
  const {walk} = require("./walk.cjs");
  const {tellStories} = require("../sweep/stories.cjs");
  const backend = await openBackend({shard: `website-${shard}`, project: PROJECT});
  const links = {};
  // A story that stops fails its own test; here its page is reported as never opened.
  await tellStories(backend.opened, {keep: true, log: ({name, payload, result}) => {
    for (const [pattern, target] of Object.entries(LINKS[name]?.(result, payload) ?? {})) links[pattern] ??= target;
  }});
  const project = process.env.GCLOUD_PROJECT;
  buildPublicPages(project);
  await loadRules();
  const database = await serveDatabase();
  const site = await serveSite(project);
  const {developmentFirebaseConfig: firebase} = await import(path.join(ROOT, "packages/web-config/firebase.ts"));
  const table = routeTable();
  const patternOf = (pathname) => table.find(({matches}) => matches.test(pathname))?.pattern ?? null;
  const mine = table.map(({pattern}) => pattern)
    .filter((pattern, index) => only ? only.some((part) => pattern.includes(part)) : index % shards === shard - 1);
  const listed = [...(await (await fetch(`${site.origin}/sitemap.xml`)).text()).matchAll(/<loc>([^<]+)<\/loc>/gu)]
    .map(([, address]) => new URL(address).pathname);
  const samples = {...Object.fromEntries(listed.map((pathname) => [patternOf(pathname), pathname])), ...await samplesFrom(backend.opened, links)};
  const pages = mine.map((pattern) => ({pattern, target: samples[pattern] ?? pattern})).filter(({target}) => !target.includes(":"));
  const inside = (href) => URL.canParse(href) && new URL(href).origin === site.origin;

  const statuses = new Map();
  const statusOf = (href) => {
    const {pathname} = new URL(href);
    if (!statuses.has(pathname)) statuses.set(pathname, fetch(site.origin + pathname, {redirect: "follow"}).then(({status}) => status, () => 0));
    return statuses.get(pathname);
  };
  const visits = new Map();
  const follow = (href) => {
    if (!inside(href)) return null;
    const url = new URL(href);
    const pattern = patternOf(url.pathname);
    if (!pattern || !mine.includes(pattern)) return null;
    const key = `${pattern}?${[...url.searchParams.keys()].sort().join("&")}`;
    const list = visits.get(key) ?? visits.set(key, new Set()).get(key);
    const target = url.pathname + url.search;
    if (list.size >= 2 && !list.has(target)) return null;
    list.add(target);
    return {target, pattern};
  };
  for (const {target} of pages) follow(site.origin + target);

  const walkAs = async (person, visited) => {
    if (!visited.length) return [];
    const account = person && backend.signedIn(person, {project, apiKey: firebase.apiKey});
    return walk({
      origin: site.origin, pages: visited, storage: account ? [account.storage] : [],
      follow: (href) => {
        const next = follow(href);
        return next && (SIGNED_IN[next.pattern] ?? null) === person ? next : null;
      },
      ready: () => document.body.innerText.trim().length > 40 || Boolean(document.querySelector("[role=progressbar]")), // eslint-disable-line no-undef
      dead: async (href) => !URL.canParse(href) || (inside(href) && await statusOf(href) >= 400),
      answer: (name, payload) => backend.answer(name, person ?? "nobody", payload),
      through: ({hostname}) => hostname === "firestore.googleapis.com", browserArgs: database.browserArgs,
      local: ({pathname}) => pathname === "/api/join-waitlist" ? {ok: true, alreadyJoined: false} : undefined,
      fulfil: (url) => {
        if (/^\/recaptcha\//u.test(url.pathname)) return VISITOR_CHECK;
        // Firebase asks which check to use, and then sends the phone its code.
        if (/\/recaptcha(?:Config|Params)$/u.test(url.pathname)) return {recaptchaSiteKey: "sample"};
        if (/accounts:sendVerificationCode$/u.test(url.pathname)) return {sessionInfo: "sample"};
        if (/:exchange\w+Token$/u.test(url.pathname)) return {token: "sample", ttl: "3600s"};
        if (/accounts:lookup$/u.test(url.pathname) && account) return {users: [account.user]};
        return undefined;
      },
    }, {workers, shots, press, fail, log});
  };
  try {
    const rows = [];
    for (const person of [null, "guest", "owner", "staff"]) {
      rows.push(...await walkAs(person, pages.filter(({pattern}) => (SIGNED_IN[pattern] ?? null) === person)));
    }
    return {rows, unopened: mine.filter((route) => !rows.some(({pattern}) => pattern === route)), said: site.said.join("").slice(-4000)};
  } finally {
    site.close();
    database.close();
  }
}

async function main() {
  const flags = Object.fromEntries(process.argv.slice(2).map((flag) => flag.replace(/^--/u, "").split("=")));
  if (!process.env.FIRESTORE_EMULATOR_HOST) throw new Error("Start the Firestore emulator and set FIRESTORE_EMULATOR_HOST.");
  const [shard, shards] = (flags.shard ?? "1/1").split("/").map(Number);
  if (flags.shots) fs.mkdirSync(flags.shots, {recursive: true});
  const report = await sweepWebsite({shard, shards, only: flags.only?.split(","), workers: Number(flags.workers ?? 3), shots: flags.shots,
    press: flags.press !== "off", fail: flags.fail !== "off", log: "log" in flags});
  if (flags.out) fs.writeFileSync(flags.out, JSON.stringify(report, null, 1));
  const news = verdict(report, JSON.parse(fs.readFileSync(path.join(__dirname, "reviewed.json"), "utf8")).website, "samplesFrom or LINKS (functions/test/screens/website.cjs)");
  console.log(`${report.rows.length} website pages opened, ${news.length ? `${news.length} problems:` : "nothing wrong."}`);
  for (const line of news) console.log(`- ${line}`);
  if (news.length && report.said) console.log(`The site's server said:\n${report.said}`);
  if (news.length) console.log("See docs/testing/screen_sweep.md.");
  return news.length ? 1 : 0;
}

if (require.main === module) {
  main().then((code) => process.exit(code), (error) => {
    console.error(error);
    process.exit(1);
  });
}
