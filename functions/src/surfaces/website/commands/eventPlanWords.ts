import {contestProgressionFor} from "../../../domain/formats/eventRunSettings";
import {currencyMinorUnitExponent} from "../../../platform/locations/marketConfig";
import type {PlanEventCallableResponse} from "../../../platform/generated/planEventCallableResponse";
import {counted, lasting, type RunPlan} from "./eventPlanSettings";

// An event plan in plain sentences, the same ones when an assistant previews
// it and when a person approves it.

type Draft = NonNullable<PlanEventCallableResponse["result"]["draft"]>;

export function basicsLines(draft: Draft): string[] {
  const lines = [`${draft.localDate} at ${draft.localStartTime} (${draft.timezone})` +
    (draft.durationMinutes ? `, for ${lasting(draft.durationMinutes)}.` : ".")];
  if (draft.venueName) {
    lines.push(`At ${draft.venueName}.${draft.placeChosen ? "" : " Someone on the team picks the exact place on the review page."}`);
  }
  if (draft.price) {
    const price = draft.price.amountMinor === 0 ? "Free" : `${money(draft.price)} each, ${draft.cancellationPolicy} refunds`;
    lines.push(`${price}, up to ${draft.capacity} guests.`);
  }
  if (draft.description) lines.push(draft.description.length > 200 ? `${draft.description.slice(0, 199)}…` : draft.description);
  return lines;
}

export function runLines(plan: RunPlan | null): string[] {
  if (!plan) return [];
  const {entry} = plan;
  const lines: string[] = [];
  if (entry.kind !== "person") {
    const who = entry.kind === "pair" ? "Pairs enter" : `Teams of up to ${entry.maxMembers} enter`;
    lines.push(`${who}.${entry.placeSolo ? ` Anyone who comes alone is put in a ${entry.kind}.` : ""}`);
  }
  if (plan.rules.length > 0) lines.push(cut(`Groups: ${plan.rules.map(ruleWords).join(", ")}.`));
  lines.push(...scheduleLines(plan));
  if (plan.result.kind === "judged") {
    lines.push(`Judges give each one a mark from ${plan.result.minimumMark} to ${plan.result.maximumMark}.`);
  }
  if (plan.questions.length > 0) lines.push(cut(`The sign-up form asks: ${plan.questions.map(({label}) => label).join("; ")}.`));
  if (plan.messages.length > 0) {
    lines.push(`Guests are told ${list(plan.messages.map((kind) => MESSAGES[kind]))}.` +
      (plan.messagesOn ? "" : " These messages aren't switched on yet, so nothing is sent for now."));
  }
  if (plan.guestPhotos) lines.push("Guests at the event can add photos.");
  return lines;
}

function scheduleLines(plan: RunPlan): string[] {
  const contests = contestProgressionFor(plan);
  if (!contests) return [];
  const spare = plan.schedule && plan.schedule.spareMinutes > 0 ? `, with ${lasting(plan.schedule.spareMinutes)} to spare` : "";
  if (contests.kind === "turns") {
    const turns = plan.schedule ? `${counted(plan.schedule.contestCount, "turn")} on stage` : "Turns on stage";
    return [`${turns}, ${counted(contests.turnMinutes, "minute")} each${contests.changeoverMinutes ?
      ` and ${counted(contests.changeoverMinutes, "minute")} between them` : ""}, at the end.`];
  }
  const shape = contests.kind === "pools" ? `Pools of ${contests.poolSize}` :
    contests.kind === "knockout" ? "A knockout" : `Pools of ${contests.poolSize}, then a knockout`;
  const courts = plan.courts ? ` on ${counted(plan.courts, "court")}` : "";
  const matches = plan.schedule ? `: ${counted(plan.schedule.contestCount, "match").replace("matchs", "matches")} of ${
    counted(contests.matchMinutes, "minute")}${spare}` : "";
  return [`${shape}${courts}${matches}.`];
}

const MESSAGES: Readonly<Record<RunPlan["messages"][number], string>> = {
  start: "who they're with", upNext: "when they're up next", results: "the result",
};

function ruleWords({fact, mode, strength}: RunPlan["rules"][number]): string {
  const name = fact.key.replace(/Band$/u, "").replace(/([A-Z])/gu, " $1").toLowerCase();
  const wish = {together: `people alike in ${name} together`, split: `people alike in ${name} apart`,
    balance: `${name} balanced`, oneOfEach: `one of each ${name}`}[mode];
  return strength === "strong" ? `${wish} wherever possible` : wish;
}

const cut = (line: string) => line.length > 300 ? `${line.slice(0, 299)}…` : line;

export function list(items: string[]): string {
  return new Intl.ListFormat("en", {type: "conjunction"}).format([...new Set(items)]);
}

export function money({amountMinor, currency}: {amountMinor: number; currency: string}): string {
  const digits = currencyMinorUnitExponent(currency) ?? 2;
  return new Intl.NumberFormat("en", {style: "currency", currency, minimumFractionDigits: 0,
    maximumFractionDigits: digits}).format(amountMinor / 10 ** digits);
}

/** What a draft can still need before it goes public. */
const MISSING: Readonly<Record<string, string>> = {
  futureActive: "a start time that hasn't passed", organizerVisibility: "a public organizer page",
  duration: "how long it lasts", venue: "the exact place", format: "the activity",
  admissionTerms: "the price and how many guests can come", distancePace: "the distance and pace",
  payments: "somewhere for guests' payments to go", plan: "a change to how it runs",
  contract: "a check of its details",
};

export function missingWords(missing: string[]): string {
  return list(missing.map((id) => MISSING[id] ?? MISSING.contract));
}
