"use strict";

// Runs the stories in stories/: real work done end to end, where each call's
// answer feeds the next. The sweep calls Functions one at a time, so many stop
// at a refusal ("approve the draft first"); a story gets them past it.
//
//   node functions/test/sweep/stories.cjs [--file=forms] [--only=part of a title] [--jobs] [--losing] [--log]

module.exports = {runStories, tellStories};

const fs = require("node:fs");
const path = require("node:path");
const {bind} = require("./world.cjs");
const {build} = require("./contractValues.cjs");
const {outsiders} = require("./verdict.cjs");
const {askAgain} = require("./sweep.cjs");
const {aboutToAnswer, answerFor, keepAnswers, loseAnswer, standIns} = require("./outsideCalls.cjs");

/** Every story, or one file's. */
function stories(file) {
  const directory = path.join(__dirname, "stories");
  const files = file ? [`${file}.cjs`] : fs.readdirSync(directory).filter((name) => name !== "common.cjs").sort();
  return files.flatMap((name) => Object.entries(require(path.join(directory, name))));
}
const LIB = path.resolve(__dirname, "../../lib");
const DAY_MS = 86400000;
const reviewed = require("./reviewed.json");

class Stopped extends Error {}
/** The rest of a story says nothing more. */
class Enough extends Error {}

/** Files a story says were uploaded, or lets the server write; any other file is still outside. */
function keepUploads() {
  const {File} = require("@google-cloud/storage");
  const uploads = Object.assign(new Map(), {folders: new Set()});
  const answers = {
    getMetadata: ({contentType, metadata, bytes}) => [{contentType, metadata, size: String(bytes.length), generation: "1"}],
    download: ({bytes}) => [bytes],
    exists: () => [true],
    delete: () => [{}],
    getSignedUrl: () => ["https://example.com/signed"],
  };
  for (const [name, answer] of Object.entries(answers)) {
    const outside = File.prototype[name];
    File.prototype[name] = async function kept(...args) {
      if (!uploads.has(this.name)) return await outside.apply(this, args);
      aboutToAnswer("storage.googleapis.com");
      return answer(uploads.get(this.name), this.name);
    };
  }
  const {save, generateSignedPostPolicyV4} = File.prototype;
  const isKept = (name) => [...uploads.folders].some((folder) => name.startsWith(`${folder}/`));
  File.prototype.generateSignedPostPolicyV4 = async function kept(...args) {
    return isKept(this.name) ? [{url: "https://example.com/upload", fields: {key: this.name}}] : await generateSignedPostPolicyV4.apply(this, args);
  };
  File.prototype.save = async function kept(bytes, options = {}) {
    if (!isKept(this.name)) return await save.call(this, bytes, options);
    aboutToAnswer("storage.googleapis.com");
    uploads.set(this.name, {bytes: Buffer.from(bytes), contentType: options.contentType, metadata: options.metadata?.metadata ?? {}});
  };
  return uploads;
}

/** What one story may do: call as a person, and set the stage. */
function teller({stage, call, now, uploads}, {title, done, log, turnAway, repeats, lost, follow, wait}) {
  const {Timestamp} = require("firebase-admin/firestore");
  const {db, seen} = stage;
  const paths = new Set();
  const undo = [];
  const put = async (at, data) => {
    paths.add(at);
    await db.doc(at).set(data);
    await follow([at]);
  };
  /** Calls a Function. If an answer was lost partway, the person must be told, and then asks again. */
  const ask = async (name, person, payload) => {
    const before = lost?.host;
    const send = async () => {
      const answer = await call(name, person, payload, {leave: true});
      for (const entry of answer.paths) paths.add(entry);
      return answer;
    };
    const first = await send();
    if (!lost?.host || before) return first;
    // It worked without that answer, so the rest of the story has nothing left to show.
    if (first.outcome.kind === "ok") throw new Enough();
    const {kind, why, where} = first.outcome;
    if (kind !== "outside") throw new Stopped(`${name} as ${person}, when ${lost.host} stops answering partway: ${kind}, ${why}${where ? ` (${where})` : ""}`);
    const second = await send();
    if (second.outcome.kind !== "ok") second.outcome.why = `asked again once ${lost.host} answers: ${second.outcome.why}`;
    return second;
  };
  let noticed = false;
  return {paths, undo, tools: {
    /** True once, after an answer was lost: for a story that asks by itself. */
    lostOne: () => {
      const now = Boolean(lost?.host) && !noticed;
      noticed ||= now;
      return now;
    },
    db, now, put, build, bind,
    /** The services outside that answer in this story, and what they were told. */
    providers: require("./providers.cjs"),
    /** Lets some minutes pass, then starts these timers. */
    later: async (minutes, ...timers) => {
      for (const at of await wait(minutes / 1440, timers)) paths.add(at);
    },
    PEOPLE: require("./world.cjs").PEOPLE,
    lib: (file) => require(path.join(LIB, file)),
    days: (count) => new Date(now.getTime() + count * DAY_MS).toISOString(),
    stamp: (date) => Timestamp.fromDate(date),
    /** What must now be true, and what it means for a person if it is not. */
    check: (holds, otherwise) => {
      if (!holds) throw new Stopped(otherwise);
    },
    /** Puts a file where an upload would have left it. */
    upload: (name, file) => uploads.set(name, file),
    /** Keeps what the server writes in a folder, and returns those files' text. */
    keepFiles: (folder) => {
      uploads.folders.add(folder);
      return () => [...uploads].filter(([name]) => name.startsWith(`${folder}/`)).map(([, {bytes}]) => bytes.toString("utf8"));
    },
    /**
     * Calls a Function, which must succeed, and returns its answer. With
     * `outside`, reaching a provider's door counts, as nothing leaves here.
     * People it is not for ask first, with the same words, and must be refused.
     * `unsure` holds the words for not sending again what may have gone out.
     */
    step: async (name, person, payload, {outside = false, unsure = null} = {}) => {
      await turnAway({title, name, payload, paths});
      const {outcome, invalid, paths: wrote, result} = await ask(name, person, payload);
      if (outcome.kind === "refused" && unsure && lost?.host && outcome.why.includes(unsure)) throw new Enough();
      const wrong = [...(outcome.kind === "ok" || (outside && outcome.kind === "outside") ? [] : [`${outcome.kind}, ${outcome.why}${outcome.where ? ` (${outcome.where})` : ""}`]),
        ...invalid.map((why) => `stores a record outside its contract: ${why}`)];
      if (wrong.length) throw new Stopped(`${name} as ${person}: ${wrong.join("; ")}\n  sent ${JSON.stringify(payload).slice(0, 600)}`);
      done.add(name);
      log({title, name, payload, result});
      const again = outcome.kind === "ok" ? await askAgain(call, name, person, payload) : null;
      for (const entry of again?.answer.paths ?? []) paths.add(entry);
      for (const why of again?.faults ?? []) repeats.push({title, name, why});
      await follow([...wrote, ...(again?.answer.paths ?? [])]);
      return result;
    },
    /** Calls a Function that must say no, with these words in its reason. */
    refuses: async (name, person, payload, words) => {
      const {outcome} = await ask(name, person, payload);
      if (outcome.kind !== "refused" || !outcome.why.includes(words)) throw new Stopped(`${name} as ${person} should refuse with "${words}": ${outcome.kind}, ${outcome.why ?? "it worked"}`);
    },
    /** Has a provider answer for the rest of this story; without this, nothing outside answers. */
    provider: answerFor,
    /** Gives this environment other settings for the rest of this story. */
    settings: (values) => {
      for (const [name, value] of Object.entries(values)) {
        const before = process.env[name];
        process.env[name] = value;
        undo.push(() => before === undefined ? delete process.env[name] : process.env[name] = before);
      }
    },
    /** Swaps one method for the rest of this story. */
    swap: (target, name, replacement) => {
      const own = Object.getOwnPropertyDescriptor(target, name);
      target[name] = replacement;
      undo.push(() => own ? Object.defineProperty(target, name, own) : delete target[name]);
    },
    /** Asks a Function that serves web requests, such as an assistant's door, and returns its whole answer. */
    page: async (name, request) => {
      const before = lost?.host;
      const send = async () => {
        const answer = await call.page(name, request, {leave: true});
        for (const entry of answer.paths) paths.add(entry);
        return answer;
      };
      let answer = await send();
      // Whoever wrote to us hears that it didn't work, and writes again.
      if (lost?.host && !before && (answer.outcome.kind !== "ok" || answer.result?.status >= 500)) answer = await send();
      const {outcome, invalid, paths: wrote, result} = answer;
      const wrong = [...(outcome.kind === "ok" ? [] : [`${outcome.kind}, ${outcome.why}${outcome.where ? ` (${outcome.where})` : ""}`]),
        ...invalid.map((why) => `stores a record outside its contract: ${why}`)];
      if (wrong.length) throw new Stopped(`${name} at ${request.path}: ${wrong.join("; ")}\n  sent ${JSON.stringify(request.body ?? {}).slice(0, 600)}`);
      log({title, name, payload: request, result});
      await follow(wrote);
      return result;
    },
    /** Does work no Function offers, remembering what it wrote. */
    backstage: async (work) => {
      seen.written.clear();
      const result = await work();
      const wrote = [...seen.written];
      for (const entry of wrote) paths.add(entry);
      await follow(wrote);
      return result;
    },
    /** Takes every practice record of one kind away for this story. */
    without: async (collection) => {
      for (const {ref} of (await db.collection(collection).get()).docs) {
        paths.add(ref.path);
        await ref.delete();
        await follow([ref.path]);
      }
    },
  }};
}

/**
 * Tells stories one after another in an opened world.
 * @param {boolean} [others] Has people a Function is not for try each step first.
 * @param {boolean} [losing] Tells each story again and again, each time without one provider's answer.
 * @param {boolean} [keep] Leaves the records they made in the world, for whatever comes next.
 * @return {Promise<{failed: object[], reached: string[], refused: object}>}
 *   What stopped, every Function that did its work, and whom each turned away.
 */
async function tellStories(opened, {only = null, file = null, keep = false, others = false, losing = false, jobs = false, times = null, log = () => {}} = {}) {
  opened.uploads ??= keepUploads();
  const done = new Set();
  const failed = [];
  const repeats = [];
  const made = new Map();
  const refused = {};
  const policies = require(path.join(LIB, "platform/callables/callable.js")).declaredCallables();
  // The next call is known to work, so only who is asking can be wrong.
  const turnAway = async ({title, name, payload, paths}) => {
    if (!others) return;
    const policy = policies.get(name)?.policy.name ?? null;
    for (const person of outsiders({name, policy}, reviewed)) {
      const {outcome, paths: wrote} = await opened.call(name, person, payload, {leave: true});
      for (const entry of wrote) paths.add(entry);
      if (outcome.kind === "refused") (refused[name] ??= new Set()).add(person);
      else failed.push({title, why: `${name} doesn't refuse the ${person} (${outcome.kind}${outcome.why ? `, ${outcome.why}` : ""}), but its policy is ${policy ?? "not declared"}`});
    }
  };
  const unattended = require("./jobs.cjs").openJobs(opened);
  const troubles = [];
  const started = new Set();
  for (const [title, run] of stories(file)) {
    if (only && !only.split("|").some((part) => title.includes(part))) continue;
    // Told whole first; then, losing, once without each answer, until a telling misses none.
    for (let skip = -1, more = true; more; skip += 1) {
      const whole = skip < 0;
      const lost = losing ? loseAnswer(whole ? Infinity : skip) : null;
      const reached = new Set();
      // What each step starts in production starts here as well.
      const note = ({faults, touched}) => {
        for (const at of touched) reached.add(at);
        if (whole) troubles.push(...faults.map((fault) => ({title, ...fault})));
      };
      const follow = async (changed) => jobs && whole && note(await unattended.settle(changed, {started}));
      const wait = async (days, timers) => {
        const before = lost?.host;
        let passed = await unattended.timers(days, timers);
        note(passed);
        // A timer that missed an answer finishes its work when it next runs.
        if (lost?.host && !before) note(passed = await unattended.timers(days + 10 / 1440, timers));
        await follow([...passed.touched]);
        return passed.touched;
      };
      const {paths, undo, tools} = teller(opened, {title, done, log, turnAway: whole ? turnAway : async () => {}, repeats, lost, follow, wait});
      try {
        await run(tools);
        for (const days of whole ? times ?? [] : []) await wait(days);
      } catch (error) {
        const which = lost?.host ? `${title} (without answer ${skip + 1}, from ${lost.host})` : title;
        if (!(error instanceof Enough)) failed.push({title: which, why: error instanceof Stopped ? error.message : String(error.stack ?? error)});
      } finally {
        keepAnswers();
        for (const back of undo.reverse()) back();
        standIns.clear();
        if (losing) opened.uploads.clear();
      }
      more = Boolean(whole ? lost?.answered : lost.host);
      for (const at of keep && whole ? paths : []) {
        const snap = opened.world.baseline.has(at) ? null : await opened.stage.db.doc(at).get();
        if (snap?.exists && !made.has(at)) made.set(at, snap.data());
      }
      await opened.world.putBack(new Set([...paths, ...reached]));
      unattended.forget();
    }
  }
  // Only now, so that no story meets what another one left behind.
  for (const [at, data] of made) await opened.stage.db.doc(at).set(data);
  await opened.world.adopt(made.keys());
  return {failed, reached: [...done].sort(), refused, repeats, troubles, started: [...started].sort()};
}

/** Tells the stories in a practice world of their own. */
async function runStories(options = {}) {
  const opened = await require("./sweep.cjs").openWorld({shard: `stories-${options.file ?? "all"}${options.only ? `-${options.only.replace(/[^a-z]+/gu, "").slice(0, 20)}` : ""}`.toLowerCase(), optional: "all",
    make: require("../screens/records.cjs").records});
  return await tellStories(opened, {others: true, ...options});
}

if (require.main === module) {
  const flag = (name) => process.argv.find((entry) => entry.startsWith(`--${name}`));
  runStories({jobs: Boolean(flag("jobs")), losing: Boolean(flag("losing")), times: flag("times")?.split("=")[1].split(",").map(Number) ?? null, only: flag("only")?.split("=")[1] ?? null, file: flag("file")?.split("=")[1] ?? null, ...(flag("log") ? {log: ({title, name, result}) => console.log(`${title}: ${name} ${JSON.stringify(result)?.slice(0, 160)}`)} : {})}).then(({failed, reached, repeats, troubles, started}) => {
    const out = flag("out")?.split("=")[1];
    if (out) fs.writeFileSync(out, JSON.stringify({failed, troubles, started, reached, repeats}, null, 1));
    else for (const {title, name, label, why, where} of troubles) console.error(`! ${name} (${title}, ${label}): ${why}${where ? ` (${where})` : ""}`);
    for (const {title, name, why} of repeats) console.error(`↻ ${name} (${title}): ${why}`);
    for (const {title, why} of failed) console.error(`✗ ${title}\n  ${why}`);
    console.log(`${reached.length} Functions did their work; ${failed.length} stories stopped.`);
    process.exit(failed.length ? 1 : 0);
  }).catch((error) => {
    // The world listens for rejections, so an unanswered one would pass in silence.
    console.error(error);
    process.exit(1);
  });
}
