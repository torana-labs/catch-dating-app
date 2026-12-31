#!/usr/bin/env node
// Runs the two example events, a pickleball tournament and a hackathon, from
// one message to the last photo on the dev project, with made-up people. It
// has no way to reach production, sends no messages and takes no money.
//
//   node tool/demo/event_trial.mjs                     says what it would do
//   node tool/demo/event_trial.mjs --apply             does it
//   node tool/demo/event_trial.mjs --remove <run>      lists what a run made
//   node tool/demo/event_trial.mjs --remove <run> --apply   removes it
import {randomInt} from "node:crypto";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {EXAMPLES, connectAssistant, openOrganizer, runHackathon, runTournament} from "./lib/event_trial/events.mjs";
import {castOf, createPeople, findTrial, removeTrial} from "./lib/event_trial/people.mjs";
import {TrialError, loginHelp, openAdmin, openDoor, targetFor} from "./lib/event_trial/world.mjs";

const RUN_ID = /^trial-\d{8}-\d{4}-[a-z0-9]{4}$/u;

export function parseArgs(argv) {
  const args = {apply: false, emulator: false, only: null, remove: null, help: false};
  for (let index = 0; index < argv.length; index++) {
    const arg = argv[index];
    if (arg === "--apply") args.apply = true;
    else if (arg === "--emulator") args.emulator = true;
    else if (arg === "--help" || arg === "-h") args.help = true;
    else if (arg === "--only") args.only = argv[++index];
    else if (arg === "--remove") args.remove = argv[++index] ?? "";
    else throw new TrialError(`I don't know ${arg}. This only runs on dev; try --help.`);
  }
  if (args.only !== null && !Object.hasOwn(EXAMPLES, args.only)) throw new TrialError("--only takes tournament or hackathon.");
  if (args.remove !== null && !RUN_ID.test(args.remove)) throw new TrialError("--remove takes a run's name, such as trial-20300105-0930-ab12.");
  return args;
}

export function newRunId(now = new Date()) {
  const stamp = now.toISOString().replace(/[-:]/gu, "");
  return `trial-${stamp.slice(0, 8)}-${stamp.slice(9, 13)}-${randomInt(36 ** 4).toString(36).padStart(4, "0")}`;
}

/** Runs one step and says how it went. */
function stepper(results, say) {
  return async (name, work, describe = () => "") => {
    const began = Date.now();
    try {
      const value = await work();
      const detail = describe(value);
      results.push({name, ok: true});
      say(`PASS  ${name}${detail ? `: ${detail}` : ""} (${Math.round((Date.now() - began) / 1000)}s)`);
      return value;
    } catch (error) {
      results.push({name, ok: false});
      say(`FAIL  ${name}: ${error.message}`);
      const help = loginHelp(error.message);
      if (help) say(`      ${help}`);
      throw Object.assign(error, {reported: true});
    }
  };
}

function describePlan(args, target, examples, say) {
  say(`This would run on ${target.emulator ? "the local emulators" : `the dev project, ${target.projectId}`}. Nothing has been changed.\n`);
  say("It would make 1 host, 2 judges, 60 guests and 1 organizer, all marked as made up, with phone numbers kept for fiction. Then:");
  for (const {title, prompt} of examples) say(`\n${title}\n  "${prompt}"\n  plan, approval, sign-ups, check-in, ${title === "Hackathon" ? "stage turns" : "matches"}, results, photos`);
  say("\nNo messages are sent and no money moves. The tournament is first shown to be refused at ₹800, then run at 0.");
  say("Three things are written directly rather than through the apps: the exact place, the start time (so it can run now) and the made-up mark.");
  say(`\nTo do it, add --apply.`);
}

async function remove(args, tools, target, say) {
  const trial = await findTrial(tools, args.remove);
  const counts = new Map();
  for (const ref of trial.refs) counts.set(ref.parent.id, (counts.get(ref.parent.id) ?? 0) + 1);
  say(`${args.remove} on ${target.projectId}: ${trial.uids.length} accounts, ${trial.organizerIds.length} organizers, ${trial.eventIds.length} events.`);
  for (const [name, count] of [...counts].sort()) say(`  ${name}: ${count}`);
  for (const line of trial.skipped) say(`  couldn't look in ${line}`);
  if (!trial.refs.length) return say("Nothing is left.");
  if (!args.apply) return say("\nNothing has been removed. To remove it, add --apply.");
  say("\nRemoving, and waiting for background work to settle...");
  const left = await removeTrial(tools, trial);
  return say(left ? `\n${left} records are still there. Run this again.` : "\nRemoved. Only receipts with no one's name in them stay, and nearly all of those expire by themselves.");
}

export async function main(argv, say = console.log) {
  const args = parseArgs(argv);
  if (args.help) {
    say("node tool/demo/event_trial.mjs [--only tournament|hackathon] [--apply]\nnode tool/demo/event_trial.mjs --remove <run> [--apply]\n" +
      "Runs on dev, or on the local emulators with --emulator. Without --apply it changes nothing.");
    return 0;
  }
  const target = targetFor(args);
  const names = Object.keys(EXAMPLES).filter((name) => args.only === null || args.only === name);
  if (args.remove !== null) {
    await remove(args, openAdmin(target), target, say);
    return 0;
  }
  if (!args.apply) {
    describePlan(args, target, names.map((name) => EXAMPLES[name]), say);
    return 0;
  }
  const runId = newRunId();
  const results = [];
  const step = stepper(results, say);
  const tools = openAdmin(target);
  say(`Run ${runId} on ${target.projectId}\n`);
  try {
    const door = await step("Sign-in to the project works", async () => {
      await tools.auth.createCustomToken("trial-check");
      return openDoor(tools, target, {say});
    });
    // 555-01xx is kept for fiction in every area code, so runs don't share numbers.
    const cast = castOf(runId, randomInt(201, 990), 60);
    // The local database locks where the real one retries, so take turns there.
    const t = {...tools, ...door, runId, cast, emulator: target.emulator, atOnce: target.emulator ? 1 : 4};
    await step("Made-up people are ready", () => createPeople(tools, runId, [cast.host, ...cast.judges, ...cast.guests]));
    const organizerId = await step("The host opens an organizer page", () => openOrganizer(t), (id) => id);
    const ask = await step("The host connects an assistant", () => connectAssistant(t, organizerId));
    for (const name of names) {
      say(`\n${EXAMPLES[name].title}`);
      try {
        await (name === "tournament" ? runTournament : runHackathon)(t, {organizerId, ask, step});
      } catch (error) {
        if (!error.reported) throw error;
        say("      The rest of this event was skipped.");
      }
    }
    say("\nAfterwards");
    await step("No message was sent to anyone", async () => {
      const queued = (await tools.db.collection("deliveryMessages").where("intent.context.organizerId", "==", organizerId).get()).docs;
      const tried = queued.filter((doc) => doc.data().attempts?.length).length;
      if (tried) throw new TrialError(`${tried} messages were tried`);
      return queued.length;
    }, (count) => `${count} notices were considered, and none was tried`);
    if (door.retried.length) say(`\nSent again after a "try again" answer: ${[...new Set(door.retried)].join(", ")} (${door.retried.length} times).`);
  } catch (error) {
    if (!error.reported) throw error;
  }
  const failed = results.filter(({ok}) => !ok);
  say(`\n${results.length - failed.length} passed, ${failed.length} failed.`);
  say(`To see what this run made: node tool/demo/event_trial.mjs --remove ${runId}${target.emulator ? " --emulator" : ""}`);
  return failed.length ? 1 : 0;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main(process.argv.slice(2)).then((code) => process.exit(code), (error) => {
    console.error(error instanceof TrialError ? error.message : error);
    process.exit(1);
  });
}
