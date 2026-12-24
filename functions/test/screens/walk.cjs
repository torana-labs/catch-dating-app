"use strict";

// Opens pages of a web app in a real browser, uses them the way a person would,
// and writes down whatever goes wrong. It knows nothing about any one app:
// admin.cjs says which pages there are and who is signed in.

module.exports = {walk};

const CORS = {"access-control-allow-origin": "*", "access-control-allow-headers": "*", "access-control-allow-methods": "*"};
const ODD = /.{0,30}(?:\bundefined\b|\bNaN\b|\[object Object\]|Invalid Date).{0,30}/gu;
const SAYS_FAILED = /didn.t load|couldn.t|could not|can.t be|unavailable|Sample outage/iu;
const CLAIMS_EMPTY = /^(?:no |none\b|nothing(?! was )|not (?:set|saved)|no one)/iu;
const LEAVES = /^sign (?:out|in)\b/iu;
const BACKS_OUT = /^(?:close|cancel|back|clear|keep|sign (?:out|in))\b/iu;

// These run inside the page.
/* eslint-disable no-undef */
const inPage = {
  /** Everything a person could notice about the page. */
  look() {
    const shown = (el) => el.matches("dialog[open]") || el.checkVisibility();
    const text = (el) => el.innerText.replace(/\s+/gu, " ").trim().slice(0, 200);
    return {url: location.pathname + location.search, text: document.body.innerText,
      alerts: [...document.querySelectorAll("[role=alert]")].filter(shown).map(text).filter(Boolean),
      links: [...document.querySelectorAll("a[href]")].filter(shown).map((el) => el.href)};
  },
  /** What still says it is working on something. */
  busy() {
    const says = /^(?:Loading|Checking|Opening)\b[^.]{0,60}(?:…|\.\.\.)$|^Loading\b/u;
    return [
      ...[...document.querySelectorAll("[aria-busy=true],[role=progressbar]")].filter((el) => el.checkVisibility())
        .map((el) => el.getAttribute("aria-label") ?? (el.textContent.trim().slice(0, 60) || el.tagName)),
      ...[...document.querySelectorAll("body *")].filter((el) => !el.children.length && says.test(el.textContent.trim()) &&
        el.checkVisibility()).map((el) => el.textContent.trim().slice(0, 60)),
    ];
  },
  /** Numbers every control that can be pressed, in the open dialog if there is one. */
  controls() {
    const shown = (el) => el.matches("dialog[open]") || el.checkVisibility({checkVisibilityCSS: true});
    const panel = [...document.querySelectorAll("dialog[open],[role=dialog],[role=alertdialog],[role=menu],[role=listbox]")]
      .filter(shown).at(-1);
    const scope = panel ?? document.querySelector("main") ?? document.body;
    const name = panel ? (panel.getAttribute("aria-label") ?? panel.querySelector("h1,h2,h3")?.innerText ?? "panel").slice(0, 40) : "";
    document.querySelectorAll("[data-press]").forEach((el) => el.removeAttribute("data-press"));
    return [...scope.querySelectorAll("button,[role=tab],[role=button],[role=menuitem],[role=option],summary,tbody tr")]
      .filter((el) => shown(el) && !el.disabled && el.getAttribute("aria-disabled") !== "true" &&
        (el.tagName !== "TR" || getComputedStyle(el.querySelector("td") ?? el).cursor === "pointer"))
      .map((el, at) => {
        el.setAttribute("data-press", at);
        return {at, panel: name, row: el.tagName === "TR",
          label: (el.getAttribute("aria-label") ?? el.innerText).replace(/\s+/gu, " ").trim().slice(0, 70)};
      });
  },
  /** Fills every empty field that can be seen with something of the right kind. */
  fill(samples) {
    const shown = (el) => el.matches("dialog[open]") || el.checkVisibility();
    const scope = [...document.querySelectorAll("dialog[open],[role=dialog]")].filter(shown).at(-1) ??
      document.querySelector("main") ?? document.body;
    const set = (el, value) => {
      Object.getOwnPropertyDescriptor(Object.getPrototypeOf(el), "value").set.call(el, value);
      for (const type of ["input", "change"]) el.dispatchEvent(new Event(type, {bubbles: true}));
    };
    let count = 0;
    for (const el of scope.querySelectorAll("input,textarea,select")) {
      if (!shown(el) || el.disabled || el.readOnly || ["search", "file"].includes(el.type)) continue;
      if (["checkbox", "radio"].includes(el.type)) {
        const chosen = el.checked || (el.type === "radio" && [...scope.querySelectorAll(`input[name="${el.name}"]`)].some((other) => other.checked));
        if (!chosen) { el.click(); count += 1; }
        continue;
      }
      if (el.value) continue;
      if (el.tagName === "SELECT") {
        const option = [...el.options].find((entry) => entry.value && !entry.disabled);
        if (option) { set(el, option.value); count += 1; }
        continue;
      }
      const label = [el.getAttribute("aria-label"), el.labels?.[0]?.innerText, el.name, el.placeholder].filter(Boolean).join(" ");
      const kind = el.inputMode === "numeric" || el.inputMode === "decimal" ? "number" : el.type;
      const byLabel = samples.byLabel.find(([pattern]) => new RegExp(pattern, "iu").test(label));
      set(el, samples.byType[kind] ?? byLabel?.[1] ?? samples.text);
      count += 1;
    }
    return count;
  },
};
/* eslint-enable no-undef */

// A date someone would type is always three weeks away.
const ahead = new Date(Date.now() + 21 * 86400000).toISOString().slice(0, 10);
const SAMPLES = {
  byType: {"date": ahead, "datetime-local": `${ahead}T18:00`, "time": "18:00", "month": ahead.slice(0, 7), "number": "5",
    "email": "sample@example.com", "url": "https://example.com/sample", "tel": "+919800000009"},
  byLabel: [["user id|\\buid\\b", "hostSweepPerson000001"], ["email", "sample@example.com"], ["\\burl\\b|link|website", "https://example.com/sample"],
    ["phone|number|whatsapp", "+919800000009"], ["organizer id|organizer$", "organizer00000000001"]],
  text: "Sample reason text",
};

/**
 * Visits every page in `pages`, and the pages those lead to that `follow` accepts.
 *
 * @param {object} app
 * @param {string} app.origin Where the app is served.
 * @param {object[]} app.pages {target, pattern} to start from.
 * @param {Function} app.follow Given a link, the {target, pattern} to visit, or null.
 * @param {Function} app.dead Given a link inside the app, whether nothing is there.
 * @param {Function} app.ready Given the page's text, whether the app has started.
 * @param {Function} app.answer Answers (name, payload) with a backend outcome.
 * @param {Function} app.fulfil Answers any other request, or undefined to block it.
 * @param {string[]} app.storage A [key, value] to keep in the browser's storage.
 * @param {number} workers Pages open at once.
 * @return {Promise<object[]>} One row per page, with what went wrong on it.
 */
async function walk(app, {workers = 3, shots = null, press = true, fail = true} = {}) {
  const {chromium} = require("playwright");
  const queue = [...app.pages];
  const seen = new Set(queue.map(({target}) => target));
  const pressedOn = new Map();
  const failedOn = new Set();
  const rows = [];

  async function visit(context, {target, pattern}) {
    const page = await context.newPage();
    const problems = [];
    const calls = new Set();
    let doing = "opening it";
    const note = (what) => problems.push({doing, what});
    let open = 0;
    let quietSince = Date.now();
    let made = null; // The call being made to fail: {name, tries, held}

    page.on("dialog", (dialog) => dialog.dismiss().catch(() => {}));
    page.on("pageerror", (error) => note(`crashed: ${error.message.split("\n")[0]}`));
    page.on("console", (message) => {
      if (message.type() === "error" && !/Failed to load resource/u.test(message.text())) note(`console error: ${message.text().slice(0, 260)}`);
    });
    await page.route((url) => url.origin !== app.origin, async (route) => {
      const request = route.request();
      const url = new URL(request.url());
      if (request.method() === "OPTIONS") return route.fulfill({status: 204, headers: CORS});
      const reply = (status, body) => route.fulfill({status, headers: CORS, contentType: "application/json", body: JSON.stringify(body)}).catch(() => {});
      if (!url.hostname.endsWith(".cloudfunctions.net")) {
        const body = await app.fulfil(url);
        return body ? reply(200, body) : route.abort().catch(() => {});
      }
      const name = url.pathname.slice(1);
      const payload = JSON.parse(request.postData() ?? "{}").data;
      open += 1;
      if (made?.name === name) {
        const which = JSON.stringify(payload);
        made.tries.set(which, (made.tries.get(which) ?? 0) + 1);
        await made.held;
        await reply(503, {error: {status: "UNAVAILABLE", message: "Sample outage."}});
      } else {
        const asked = doing;
        const done = await app.answer(name, payload);
        calls.add(name);
        // Refusing what a person typed is fine. Refusing what the page itself
        // sent, or the page's own load, is not.
        const ours = done.kind === "broken" || (done.kind === "refused" && (asked === "opening it" || done.code === "invalid-argument"));
        if (ours && !made) problems.push({doing: asked, what: `${name} ${done.kind}: ${done.why}`, sent: JSON.stringify(payload)?.slice(0, 300)});
        await reply(done.status, done.body);
      }
      open -= 1;
      quietSince = Date.now();
    });

    const look = () => page.evaluate(inPage.look);
    const goTo = async () => {
      const load = () => page.goto(`${app.origin}${target}`, {waitUntil: "domcontentloaded", timeout: 60000});
      // The page may be moving itself elsewhere at that moment, which stops ours.
      for (let tries = 1; ; tries += 1) {
        try {
          await load();
          break;
        } catch (error) {
          if (tries === 3 || !/ERR_ABORTED/u.test(error.message)) throw error;
          await page.waitForTimeout(400);
        }
      }
      await page.waitForFunction(app.ready, app.readyWith, {timeout: 20000}).catch(() => note("the page stayed blank"));
    };
    const settle = async (limit = 15000) => {
      const start = Date.now();
      let left = [];
      let shown = "";
      let still = 0; // Looks in a row that found the same page.
      quietSince = Math.max(quietSince, start - 250);
      while (Date.now() - start < limit) {
        await page.waitForTimeout(60);
        if (open) continue;
        left = await page.evaluate(inPage.busy).catch(() => ["the page went away"]);
        // A busy machine draws long after the last answer, so the page has to stop changing too.
        const now = await page.evaluate(() => document.body.innerHTML).catch(() => null);
        still = now !== null && now === shown ? still + 1 : 0;
        shown = now;
        if (!left.length && still >= 4 && Date.now() - quietSince > 300) break;
      }
      return left;
    };
    const judge = (state, before = {alerts: []}) => {
      for (const alert of state.alerts) if (!before.alerts.includes(alert) && doing === "opening it") note(`says: ${alert}`);
      for (const [odd] of state.text.matchAll(ODD)) note(`odd text: ${odd.trim()}`);
      for (const link of state.links) if (app.dead(link)) note(`link that goes nowhere: ${link.replace(app.origin, "")}`);
    };

    await goTo();
    for (const left of await settle()) note(`still loading: ${left}`);
    const first = await look();
    judge(first);
    for (const link of first.links) join(app.follow(link));
    if (shots) await page.screenshot({path: `${shots}/${target.replace(/[^a-z0-9]+/giu, "_").slice(0, 90)}.png`, fullPage: true}).catch(() => {});

    if (fail) await failEach();
    if (press) await pressEach();
    rows.push({target, pattern, calls: [...calls], problems});
    await page.close();

    /** Loads the page again with each of its calls held, then failed. */
    async function failEach() {
      const usual = new Set(first.text.split("\n").map((line) => line.trim()));
      const claims = (text) => text.split("\n").map((line) => line.trim()).filter((line) => !usual.has(line) && CLAIMS_EMPTY.test(line));
      for (const name of [...calls]) {
        if (failedOn.has(`${pattern} ${name}`)) continue;
        failedOn.add(`${pattern} ${name}`);
        let release;
        made = {name, tries: new Map(), held: new Promise((resolve) => { release = resolve; })};
        const kept = problems.length;
        await goTo();
        for (let tick = 0; tick < 300 && !made.tries.size; tick += 1) await page.waitForTimeout(50);
        const asked = made.tries.size > 0;
        await page.waitForTimeout(500);
        const waiting = claims((await look()).text);
        release();
        // The app tries a failed load once more before it gives up.
        for (let tick = 0; tick < 60 && [...made.tries.values()].some((times) => times < 2); tick += 1) await page.waitForTimeout(50);
        const left = await settle(5000);
        const {text} = await look();
        made = null;
        const crashes = problems.splice(kept).filter(({what}) => /^crashed|blank/u.test(what));
        doing = `failing ${name}`;
        for (const {what} of crashes) note(what);
        for (const line of waiting) note(`claims before the answer came: ${line}`);
        for (const line of claims(text)) note(`claims after the load failed: ${line}`);
        for (const line of left) note(`still loading after the load failed: ${line}`);
        if (!asked) note("the page did not ask for it again");
        else if (!SAYS_FAILED.test(text)) note("shows nothing when the load fails");
      }
      doing = "opening it";
      await goTo();
      await settle();
    }

    /** Presses everything: rows, then each control, then each again with its form filled in. */
    async function pressEach() {
      const known = pressedOn.get(pattern) ?? pressedOn.set(pattern, new Set()).get(pattern);
      const idOf = ({panel, row, label}) => `${panel}|${row ? "row" : label.replace(/\d+/gu, "#")}`;
      const redrawn = new Set();
      for (let round = 0; round < 80; round += 1) {
        const found = (await page.evaluate(inPage.controls).catch(() => [])).filter(({label}) => !LEAVES.test(label));
        let next = found.find((mark) => mark.row && !known.has(idOf(mark))) ?? found.find((mark) => !known.has(idOf(mark)));
        let filled = false;
        if (!next) {
          next = found.find((mark) => !mark.row && !BACKS_OUT.test(mark.label) && !known.has(`filled ${idOf(mark)}`));
          if (next) {
            known.add(`filled ${idOf(next)}`);
            filled = await page.evaluate(inPage.fill, SAMPLES) > 0;
            if (!filled) continue;
          }
        }
        if (!next) {
          // A press may have closed, filtered or moved the page: look once more from the start.
          doing = "opening it again";
          await goTo();
          await settle();
          const again = (await page.evaluate(inPage.controls)).filter(({label}) => !LEAVES.test(label));
          if (again.every((mark) => known.has(idOf(mark)))) break;
          continue;
        }
        known.add(idOf(next));
        const before = await look();
        doing = `${next.panel ? `${next.panel} > ` : ""}${next.row ? "a row" : next.label}${filled ? ", filled in" : ""}`;
        const missed = await page.click(`[data-press="${next.at}"]`, {timeout: 2500}).then(() => null, (error) => error.message);
        if (missed && !redrawn.has(idOf(next)) && !await page.$(`[data-press="${next.at}"]`)) {
          // The page drew itself again and replaced it: find it once more.
          redrawn.add(idOf(next));
          known.delete(idOf(next));
          known.delete(`filled ${idOf(next)}`);
          continue;
        }
        if (missed) note(/intercepts pointer events/u.test(missed) ? "can't be pressed: something covers it" : "can't be pressed");
        for (const left of await settle(8000)) note(`still loading: ${left}`);
        const after = await look();
        judge(after, before);
        for (const link of after.links) join(app.follow(link));
        const moved = after.url.split("?")[0] !== first.url.split("?")[0];
        if (after.url !== before.url) join(app.follow(`${app.origin}${after.url}`));
        if (moved || missed) {
          doing = "opening it again";
          await goTo();
          await settle();
        }
      }
    }
  }

  function join(next) {
    if (!next || seen.has(next.target)) return;
    if ([...seen].length > 400) return;
    seen.add(next.target);
    queue.push(next);
  }

  let active = 0;
  await Promise.all(Array.from({length: workers}, async () => {
    const browser = await chromium.launch({channel: "chromium"});
    const context = await browser.newContext({viewport: {width: 1360, height: 900}, locale: "en-IN", timezoneId: "Asia/Kolkata"});
    await context.addInitScript(([key, value]) => localStorage.setItem(key, value), app.storage); // eslint-disable-line no-undef
    while (queue.length || active) {
      const next = queue.shift();
      if (!next) { await new Promise((resolve) => setTimeout(resolve, 100)); continue; }
      active += 1;
      try {
        await visit(context, next);
      } catch (error) {
        rows.push({...next, calls: [], problems: [{doing: "checking it", what: `the check stopped: ${error.message.split("\n")[0]}`}]});
      }
      active -= 1;
    }
    await browser.close();
  }));
  return rows;
}
