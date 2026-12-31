import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import {createRequire} from "node:module";
import {fileURLToPath} from "node:url";
import {brandHosts} from "./metaTrafficCheck.mjs";
/**
 * The walkthrough booking's sign-in, end to end in real browsers, against the
 * built website: a local build or the release container.
 *
 * The booking page signs the visitor in from inside its details form. When
 * the sign-in sheet was drawn inside that form, Chromium and WebKit stopped
 * the sheet's submit at the outer form, React never saw it, and the browser
 * submitted the form itself: "Text me a code" reloaded the page on the first
 * step, sent no code and showed no error. jsdom does not do this, so only a
 * real browser on the real build shows it.
 *
 * Each engine and width runs the whole flow: pick a time, fill in the
 * details, open the sheet (the desktop dropdown hangs from its button, Escape
 * closes it and gives the button focus back), then a send that fails, a send
 * that works, a wrong code, an expired code, a new code and the right one,
 * which books. The page must never reload, the time and details must survive
 * each failure, the sheet's forms must sit outside the page's form, and
 * exactly one booking must be sent, for the chosen time.
 *
 * Firebase, App Check, reCAPTCHA and the booking callables are stand-ins
 * here; every other outside request is refused. So no text is sent, no
 * CAPTCHA is shown and nothing reaches a live project. The site server
 * itself talks to the project it is configured for (production, in the
 * release container), so the page reaches it only to read: GET and HEAD,
 * and none of /api/* except the read-only routes in `siteReadOnlyApi`. Any
 * other request on the site's own origin is refused and fails the run,
 * naming its method and path, never its body.
 *
 * Like containerTagCheck.mjs, it runs main's copy without npm ci: Playwright
 * comes from TAG_CHECK_MODULES, and the labels are read from the release
 * source, so it presses the buttons the release draws.
 */

export const testNumber = {local: "9800000001", e164: "+919800000001"};
export const rightCode = "123456";
export const expiredCode = "000000";
export const wrongCode = "111111";

/** The object literal `export const <name> = {...}` in a content file. */
function block(source, name) {
  const start = source.indexOf(`export const ${name} = {`);
  assert.ok(start >= 0, `the content declares ${name}`);
  const end = source.indexOf("\n};", start);
  return source.slice(start, end);
}

/** The first `key: "value"` in a block, at any depth. */
function value(source, key) {
  const found = source.match(new RegExp(`^\\s+${key}: "([^"]+)",?\\s*$`, "mu"))?.[1];
  assert.ok(found, `the copy names ${key}`);
  return found;
}

/** The labels the check presses and reads, from the release's own copy. */
export function releaseCopy(sourceRoot) {
  const read = file => fs.readFileSync(path.join(sourceRoot, file), "utf8");
  const signIn = block(read("website/src/content/account.ts"), "signInCopy");
  // The code step's shared words; a release from before them kept its own in signInCopy.
  const sharedWords = "packages/web-data/src/phone.ts";
  const shared = fs.existsSync(path.join(sourceRoot, sharedWords)) ? block(read(sharedWords), "phoneCodeCopy") : null;
  const booking = block(read("website/src/content/walkthroughBooking.ts"), "walkthroughBookingCopy");
  const page = JSON.parse(read("website/src/content/playbook/pages/host/walkthrough.json"));
  const leadForm = JSON.stringify(page).match(/"leadForm":\{[^]*?"fields":(\[[^\]]*\])/u)?.[1];
  assert.ok(leadForm, "the walkthrough page has a lead form");
  const labels = Object.fromEntries(JSON.parse(leadForm).map(field => [field.name, field.label]));
  const done = booking.slice(booking.indexOf("  done: {"));
  return {
    host: brandHosts(JSON.parse(read("packages/brand/brand.json")))[0],
    signIn: {
      ...Object.fromEntries(["title", "phone", "sendCode", "code", "verify"].map(key => [key, value(signIn, key)])),
      // The first send is refused as one too many.
      failed: shared ? value(shared, "tooManyRequests") : value(signIn, "failed"),
      incorrectCode: shared ? value(shared, "invalidCode") : value(signIn, "incorrectCode"),
      expired: shared ? value(shared, "verificationExpired") : value(signIn, "expired"),
      // After an expired code: Resend on the code step, or the first button again.
      sendAgain: shared ? value(shared, "resend") : value(signIn, "sendCode"),
    },
    continue: value(booking, "continue"),
    confirmAndBook: value(booking, "confirmAndBook"),
    doneNext: value(done, "next"),
    details: {name: labels.name ?? value(booking, "name"), organization: labels.orgName ?? value(booking, "organization"),
      whatYouRun: labels.whatYouHost ?? value(booking, "whatYouRun")},
  };
}

/**
 * The site's own API routes the page may read through the server. None: the
 * booking page needs no /api route, and /api/join-waitlist (a write) and
 * /api/form-domain (a function call) both reach the configured project.
 */
export const siteReadOnlyApi = new Set();

/** Why the check refuses a request on the site's own origin ("METHOD /path"), or null to forward it. */
export function siteRequestRefusal({method, pathname}) {
  const verb = String(method).toUpperCase();
  const isApi = pathname === "/api" || pathname.startsWith("/api/");
  if (verb !== "GET" && verb !== "HEAD") return `${verb} ${pathname}`;
  if (isApi && !siteReadOnlyApi.has(pathname.replace(/\/+$/u, ""))) return `${verb} ${pathname}`;
  return null;
}

/**
 * Forwards one request on the site's origin to the server under test, or
 * records its refusal in `refused` and returns null. `send` is fetch.
 */
export async function forwardSiteRequest({method, url, headers, baseUrl, origin, refused, send = fetch}) {
  const {pathname, search} = new URL(url);
  const refusal = siteRequestRefusal({method, pathname});
  if (refusal) {
    refused.push(refusal);
    return null;
  }
  const response = await send(`${baseUrl}${pathname}${search}`, {method, headers, redirect: "manual"});
  const answered = Object.fromEntries(response.headers);
  if (answered.location) answered.location = answered.location.replace(baseUrl, origin);
  return {status: response.status, headers: answered, body: Buffer.from(await response.arrayBuffer())};
}

/** Two open days from tomorrow, in the callable's shape. */
export function standInSlots(now = Date.now()) {
  const day = offset => new Date(now + offset * 86_400_000).toISOString().slice(0, 10);
  const slot = (date, hour) => {
    const startAt = `${date}T${String(hour).padStart(2, "0")}:30:00.000Z`;
    return {startAt, endAt: startAt.replace(":30:00", ":59:00"), label: `${date} ${hour + 5}:00 IST`};
  };
  const [first, second] = [day(2), day(3)];
  return {timeZone: "Asia/Kolkata", utcOffset: "+05:30", bookingOpen: true, slotMinutes: 30, generatedAt: new Date(now).toISOString(),
    days: [{date: first, weekday: 1, label: "Day one", slots: [slot(first, 4), slot(first, 5)]},
      {date: second, weekday: 2, label: "Day two", slots: [slot(second, 6)]}],
    followUp: {channel: "whatsapp", mode: "staff_reply"}};
}

function standInToken() {
  const part = object => Buffer.from(JSON.stringify(object)).toString("base64url");
  const now = Math.floor(Date.now() / 1000);
  const uid = "standinuid000000000000000000";
  return `${part({alg: "RS256", typ: "JWT"})}.${part({iss: "https://securetoken.google.com/stand-in", aud: "stand-in", sub: uid,
    user_id: uid, phone_number: testNumber.e164, iat: now, exp: now + 3600, auth_time: now,
    firebase: {sign_in_provider: "phone", identities: {phone: [testNumber.e164]}}})}.c3RhbmQtaW4`;
}

/** reCAPTCHA and App Check's script: runs every callback at once and answers with a stand-in token. */
export const recaptchaStandIn = `window.grecaptcha = {ready: (done) => done(), render: (element, options) => {window.__standInCaptcha = options; window.__standInCaptchaHost = element; return 0;},
  execute: () => setTimeout(() => window.__standInCaptcha && window.__standInCaptcha.callback && window.__standInCaptcha.callback("stand-in"), 20),
  getResponse: () => "stand-in", reset: () => undefined,
  enterprise: {ready: (done) => done(), execute: async () => "stand-in", render: () => 0}};
(function () {var script = document.currentScript; var onload = script && /onload=([^&]+)/.exec(script.src); if (onload && window[onload[1]]) window[onload[1]]();})();`;

/** The host is the domain itself or one of its subdomains, never a lookalike such as evilcloudfunctions.net. */
export const onDomain = (hostname, domain) => hostname === domain || hostname.endsWith(`.${domain}`);

/**
 * Answers one outside request, or null to refuse it. `state` counts the sends
 * and holds the bookings: the first send fails, later ones work; the right
 * code signs in, the expired code has expired, any other is wrong.
 */
export function standInAnswer(state, {hostname, pathname, body}) {
  const ok = result => ({status: 200, json: result});
  const refused = (status, message) => ({status, json: {error: {code: status, message, errors: [{message}]}}});
  if (onDomain(hostname, "cloudfunctions.net") || onDomain(hostname, "run.app")) {
    const name = pathname.split("/").pop();
    if (name === "getWalkthroughSlots") return ok({result: state.slots});
    if (name === "bookWalkthrough") {
      const request = JSON.parse(body || "{}").data ?? {};
      state.bookings.push(request);
      const slot = state.slots.days.flatMap(day => day.slots).find(open => open.startAt === request.slotStartAt);
      if (!slot) return refused(400, "unknown slot");
      const bookingId = `wt-${"a1".repeat(20)}`;
      return ok({result: {bookingId, status: "booked", slot, timeZone: "Asia/Kolkata", followUp: {channel: "whatsapp", mode: "staff_reply"},
        managePath: `/start/walkthrough/manage?booking=${bookingId}`, idempotentReplay: false}});
    }
    return null;
  }
  if (hostname === "www.google.com" && pathname.startsWith("/recaptcha/")) return {status: 200, script: recaptchaStandIn};
  if (onDomain(hostname, "firebaseappcheck.googleapis.com")) return ok({token: standInToken(), ttl: "3600s"});
  if (hostname === "identitytoolkit.googleapis.com") {
    const operation = pathname.split("/").pop();
    if (operation === "recaptchaParams") return ok({recaptchaSiteKey: "stand-in"});
    if (operation === "recaptchaConfig") return ok({recaptchaEnforcementState: [], recaptchaKey: ""});
    if (operation === "accounts:sendVerificationCode") {
      state.sends.push(JSON.parse(body || "{}").phoneNumber);
      return state.sends.length === 1 ? refused(400, "TOO_MANY_ATTEMPTS_TRY_LATER") : ok({sessionInfo: `stand-in-${state.sends.length}`});
    }
    if (operation === "accounts:signInWithPhoneNumber") {
      const code = JSON.parse(body || "{}").code;
      if (code === expiredCode) return refused(400, "SESSION_EXPIRED");
      if (code !== rightCode) return refused(400, "INVALID_CODE");
      return ok({idToken: standInToken(), refreshToken: "stand-in", expiresIn: "3600", localId: "standinuid000000000000000000",
        isNewUser: false, phoneNumber: testNumber.e164});
    }
    if (operation === "accounts:lookup") {
      const now = String(Date.now());
      return ok({users: [{localId: "standinuid000000000000000000", phoneNumber: testNumber.e164, lastLoginAt: now, createdAt: now,
        providerUserInfo: [{providerId: "phone", rawId: testNumber.e164, phoneNumber: testNumber.e164}]}]});
    }
    return null;
  }
  if (hostname === "securetoken.googleapis.com") {
    const token = standInToken();
    return ok({access_token: token, id_token: token, refresh_token: "stand-in", expires_in: "3600",
      user_id: "standinuid000000000000000000", token_type: "Bearer"});
  }
  return null;
}

/** What one run must show, as failures. */
export function verdict({label, loads, sameDocument, sends, bookings, chosen, steps, refused = []}) {
  const failures = [];
  for (const request of new Set(refused)) failures.push(`${label}: the page sent ${request} to its own origin, which the check refuses`);
  if (loads > 1 || !sameDocument) failures.push(`${label}: the page reloaded after it opened`);
  if (sends.length !== 3 || sends.some(number => number !== testNumber.e164)) {
    failures.push(`${label}: expected three code sends to ${testNumber.e164}, saw ${JSON.stringify(sends)}`);
  }
  if (bookings.length !== 1) failures.push(`${label}: expected one booking, saw ${bookings.length}`);
  else if (bookings[0].slotStartAt !== chosen) failures.push(`${label}: booked ${bookings[0].slotStartAt}, not the chosen ${chosen}`);
  for (const [step, problem] of Object.entries(steps)) if (problem) failures.push(`${label}: ${step}: ${problem}`);
  return failures;
}

async function run({browser, baseUrl, copy, width, phase, evidence}) {
  const origin = `https://${copy.host}`;
  const state = {slots: standInSlots(), sends: [], bookings: [], refused: []};
  const context = await browser.newContext({viewport: {width, height: 900}});
  const steps = {};
  let loads = 0;
  let page = null, shots = 0;
  // With an evidence folder, each key moment is saved as a screenshot: the
  // proof a person can look at, and the failure point when a run fails.
  const shoot = async (name) => {
    if (!evidence || !page) return;
    const file = `${slug(evidence.label)}-${String(++shots).padStart(2, "0")}-${slug(name)}.png`;
    await page.screenshot({path: path.join(evidence.dir, file)}).catch(() => {});
  };
  try {
    await context.route(url => url.origin !== origin, async route => {
      const request = route.request();
      const url = new URL(request.url());
      if (request.method() === "OPTIONS") {
        return route.fulfill({status: 204, headers: {"access-control-allow-origin": "*", "access-control-allow-headers": "*",
          "access-control-allow-methods": "*"}});
      }
      const answer = standInAnswer(state, {hostname: url.hostname, pathname: url.pathname, body: request.postData()});
      if (!answer) return route.abort();
      const headers = {"access-control-allow-origin": "*"};
      if (answer.script) return route.fulfill({status: 200, headers, contentType: "text/javascript", body: answer.script});
      return route.fulfill({status: answer.status, headers, contentType: "application/json", body: JSON.stringify(answer.json)});
    });
    await context.route(`${origin}/**`, async route => {
      const request = route.request();
      const answer = await forwardSiteRequest({method: request.method(), url: request.url(), headers: request.headers(),
        baseUrl, origin, refused: state.refused});
      if (!answer) return route.abort("blockedbyclient");
      return route.fulfill(answer);
    });
    page = await context.newPage();
    page.on("load", () => {loads += 1;});
    phase.at = "open the page";
    await page.goto(`${origin}/host/walkthrough/`, {waitUntil: "load", timeout: 30_000});
    // A reload drops this; history updates keep it.
    await page.evaluate(() => {window.__walkthroughCheckDocument = true;});
    phase.at = "pick a time";
    const time = page.getByRole("radio", {name: /AM|PM/u}).first();
    await time.click({timeout: 15_000});
    const chosen = state.slots.days[0].slots[0].startAt;
    await page.getByRole("button", {name: copy.continue, exact: true}).click();
    phase.at = "fill in the details";
    await page.getByRole("textbox", {name: copy.details.name}).fill("Asha Rivera");
    await page.getByRole("textbox", {name: copy.details.organization}).fill("Example Hosts Club");
    await page.getByRole("textbox", {name: copy.details.whatYouRun}).fill("Run club");
    const book = page.getByRole("button", {name: copy.confirmAndBook});
    // From the keyboard first, so every engine gives the button focus (WebKit
    // does not focus a clicked button, as in Safari).
    await book.focus();
    await page.keyboard.press("Enter");
    await shoot("details filled");
    phase.at = "open the sign-in sheet";
    const sheet = page.getByRole("dialog", {name: copy.signIn.title});
    await sheet.waitFor();
    steps["sheet outside the page's form"] = await sheet.evaluate(element => {
      const nested = [...element.querySelectorAll("form")].some(form => form.parentElement?.closest("form"));
      const insidePageForm = Boolean(element.closest("form"));
      return nested || insidePageForm ? "the sheet or one of its forms is inside another form" : null;
    });
    if (width >= 900) {
      steps["dropdown hangs from its button"] = await page.evaluate(([button, panel]) => {
        const from = button.getBoundingClientRect(), to = panel.getBoundingClientRect();
        const below = to.top >= from.bottom - 1 && to.top - from.bottom < 24;
        const above = to.bottom <= from.top + 1 && from.top - to.bottom < 24;
        const overlaps = to.right > from.left && to.left < from.right;
        return (below || above) && overlaps ? null : `panel ${JSON.stringify(to)} is not beside button ${JSON.stringify(from)}`;
      }, [await book.elementHandle(), await sheet.elementHandle()]);
    }
    phase.at = "close it with Escape";
    await page.keyboard.press("Escape");
    await sheet.waitFor({state: "hidden"});
    steps["Escape gives the button focus back"] = await book.evaluate(button => document.activeElement === button ? null :
      `focus is on ${document.activeElement?.tagName} "${document.activeElement?.textContent?.trim().slice(0, 40)}"`);
    await book.click();
    await sheet.waitFor();
    phase.at = "type the number";
    const number = sheet.getByRole("textbox", {name: copy.signIn.phone});
    await sheet.locator("input[type=tel]:not([readonly])").waitFor();
    await number.fill(testNumber.local);
    const expectText = async (step, text) => {
      steps[step] = await sheet.getByText(text).waitFor({timeout: 10_000}).then(() => null, () => `"${text}" never showed`);
    };
    await sheet.getByRole("button", {name: copy.signIn.sendCode}).click();
    await page.waitForTimeout(1_000);
    await shoot("after Text me a code");
    const stayed = await page.evaluate(() => window.__walkthroughCheckDocument === true).catch(() => false);
    if (!stayed) {
      // The bug this check exists for: the browser submitted the form itself.
      steps["Text me a code keeps the page"] = "the page reloaded: the sheet's form was submitted by the browser, not the page";
      return {loads, sameDocument: false, sends: state.sends, bookings: state.bookings, chosen: null, steps, refused: state.refused};
    }
    await expectText("a failed send says so", copy.signIn.failed);
    steps["the details survive a failure"] = await page.getByRole("textbox", {name: copy.details.name}).inputValue()
      .then(typed => typed === "Asha Rivera" ? null : `the name reads "${typed}"`);
    await sheet.getByRole("button", {name: copy.signIn.sendCode}).click();
    phase.at = "wait for the code field";
    const code = sheet.getByRole("textbox", {name: copy.signIn.code});
    await code.waitFor();
    await shoot("code field");
    steps["reCAPTCHA renders in the sheet, outside the page's form"] = await sheet.evaluate((panel) => {
      const host = window.__standInCaptchaHost;
      const element = typeof host === "string" ? document.getElementById(host) : host;
      if (!element) return "reCAPTCHA never rendered";
      return panel.contains(element) && !element.closest("form") ? null : "the reCAPTCHA container is outside the sheet or inside a form";
    });
    await code.fill(wrongCode);
    await sheet.getByRole("button", {name: copy.signIn.verify, exact: true}).click();
    await expectText("a wrong code says so", copy.signIn.incorrectCode);
    await code.fill(expiredCode);
    await sheet.getByRole("button", {name: copy.signIn.verify, exact: true}).click();
    await expectText("an expired code says so", copy.signIn.expired);
    await sheet.getByRole("button", {name: copy.signIn.sendAgain}).click();
    await code.fill(rightCode);
    await sheet.getByRole("button", {name: copy.signIn.verify, exact: true}).click();
    phase.at = "enter the right code";
    steps["the right code books"] = await page.getByText(copy.doneNext).waitFor({timeout: 15_000})
      .then(() => null, () => `"${copy.doneNext}" never showed`);
    await shoot("booked");
    const sameDocument = await page.evaluate(() => window.__walkthroughCheckDocument === true);
    return {loads, sameDocument, sends: state.sends, bookings: state.bookings, chosen, steps, refused: state.refused};
  } catch (error) {
    await shoot(`failed at ${phase.at}`);
    throw error;
  } finally {await context.close();}
}

const slug = (text) => text.toLowerCase().replace(/[^a-z0-9]+/gu, "-").replace(/^-|-$/gu, "");

export async function checkWalkthroughSignIn({baseUrl, sourceRoot, engines, widths = [390, 1280], evidenceDir = null}) {
  const copy = releaseCopy(sourceRoot);
  const results = [], failures = [];
  for (const [name, engine] of Object.entries(engines)) {
    const browser = await engine.launch();
    try {
      for (const width of widths) {
        const label = `${name} ${width}px`;
        try {
          const phase = {at: "start"};
          const evidence = evidenceDir ? {dir: evidenceDir, label} : null;
          const result = await run({browser, baseUrl, copy, width, phase, evidence}).catch((error) => {
            throw new Error(`${phase.at}: ${String(error.message).split("\n")[0]}`);
          });
          failures.push(...verdict({label, ...result}));
          results.push({label, sends: result.sends.length, bookings: result.bookings.length, loads: result.loads});
        } catch (error) {failures.push(`${label}: ${String(error.message).split("\n")[0]}`);}
      }
    } finally {await browser.close();}
  }
  if (failures.length) assert.fail(failures.join("\n"));
  return {host: copy.host, results};
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [baseUrl, sourceRoot = fileURLToPath(new URL("../../../", import.meta.url))] = process.argv.slice(2);
  assert.match(baseUrl ?? "", /^http:\/\/127\.0\.0\.1:\d+$/u, "Usage: walkthroughSignInCheck.mjs http://127.0.0.1:<port> [source]");
  const modules = process.env.TAG_CHECK_MODULES ?? fileURLToPath(new URL("../../", import.meta.url));
  const playwright = createRequire(path.join(modules, "package.json"))("playwright");
  const names = (process.env.WALKTHROUGH_CHECK_ENGINES ?? "chromium,webkit").split(",").map(name => name.trim()).filter(Boolean);
  const engines = Object.fromEntries(names.map(name => [name, playwright[name]]));
  // WALKTHROUGH_CHECK_EVIDENCE names a folder for the screenshots; it is created if missing.
  const evidenceDir = process.env.WALKTHROUGH_CHECK_EVIDENCE ? path.resolve(process.env.WALKTHROUGH_CHECK_EVIDENCE) : null;
  if (evidenceDir) fs.mkdirSync(evidenceDir, {recursive: true});
  console.log(JSON.stringify(await checkWalkthroughSignIn({baseUrl, sourceRoot, engines, evidenceDir}), null, 2));
}
