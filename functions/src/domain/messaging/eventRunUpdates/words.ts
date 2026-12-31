import type {
  EventContestDocument,
  EventEntryDocument,
  EventRunUpdateDocument,
  EventSuccessAssignmentDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {leadFirstName} from "../catchMessaging/catchTemplates";

// The wording of every message a running event sends, in one place. Each
// returns null when there is nothing true left to say.

/** A headline for an email's subject, and the sentence every way carries. */
export interface UpdateWords {
  headline: string;
  text: string;
}

export interface EntryFacts {
  board: EventContestDocument;
  entry: Pick<EventEntryDocument, "kind" | "name">;
  entryId: string;
  /** The other people in the entry, by the names on the guest list. */
  others: readonly string[];
  clock: (millis: number) => string;
}

/** Who they are with, and when and where they begin. */
export function startWords({board, entry, entryId, others, clock}: EntryFacts):
  UpdateWords | null {
  const first = board.contests
    .filter((contest) => contest.status === "scheduled" &&
      contest.startsAtMillis !== null &&
      contest.sides.some((side) => side.entryId === entryId))
    .sort((a, b) => a.startsAtMillis! - b.startsAtMillis!)[0];
  const at = first && clock(first.startsAtMillis!);
  const place = first && resourceLabel(board, first.resourceUnitId);
  const when = !first ? null : first.stage === "turn" ?
    `You're on stage at ${at}.` :
    `First match ${at}${place ? `, ${place}` : ""}.`;
  const team = teamWords(entry, others);
  if (!team && !when) return null;
  return {headline: "your start time",
    text: [team, when].filter(Boolean).join(" ")};
}

function teamWords({kind, name}: EntryFacts["entry"],
  others: readonly string[]): string | null {
  const people = nameList(others);
  if (kind === "person") return null;
  if (kind === "pair") return people && `You're playing with ${people}.`;
  return `Your team is ${name}${people ? `, with ${people}` : ""}.`;
}

/** They are on now, or right after whoever is on stage. */
export function upNextWords({board, entryId}: EntryFacts, contestId: string):
  UpdateWords | null {
  const contest = board.contests.find(({id}) => id === contestId);
  if (!contest?.sides.some((side) => side.entryId === entryId)) return null;
  const headline = "you're up next";
  if (contest.stage === "turn") {
    if (contest.status === "called") {
      return {headline, text: "You're on stage now."};
    }
    return contest.status !== "scheduled" ? null :
      {headline, text: "You're on stage next. Come to the stage."};
  }
  if (contest.status !== "called") return null;
  const place = resourceLabel(board, contest.resourceUnitId);
  const other = board.entries.find((entry) => entry.entryId !== entryId &&
    contest.sides.some((side) => side.entryId === entry.entryId));
  return {headline, text: ["You're on now", place && `on ${place}`,
    other && `against ${other.name}`].filter(Boolean).join(" ") + "."};
}

/** The results are out, and where they finished when that is certain. */
export function resultWords(facts?: EntryFacts): UpdateWords {
  const headline = "the results are out";
  const place = facts?.board.placings.find(({entryId}) =>
    entryId === facts.entryId)?.place;
  if (!facts || place === undefined) {
    return {headline, text: "The results are out."};
  }
  const {board, entry} = facts;
  const who = entry.kind === "team" ? entry.name : "You";
  return {headline, text:
    `The results are out. ${who} finished ${ordinal(place)} of ` +
      `${board.entries.length}.`};
}

export const photoWords: UpdateWords = {headline: "the photos are ready",
  text: "The photos from the event are ready to see."};

/** The group the host put them in, for an event without matches. */
export function groupWords({unitLabel, groupRotationSlots}:
  EventSuccessAssignmentDocument, others: readonly string[]):
  UpdateWords | null {
  const label = groupRotationSlots?.[0]?.unitLabel ?? unitLabel;
  const people = nameList(others);
  if (!label && !people) return null;
  return {headline: "your group", text: !label ? `You're with ${people}.` :
    `You're in ${label}${people ? `, with ${people}` : ""}.`};
}

/** Where they play one round, and with whom. */
export function roundWords(assignment: EventSuccessAssignmentDocument,
  roundIndex: number, nameOf: (uid: string) => string | undefined):
  UpdateWords | null {
  const headline = "you're up next";
  const slot = assignment.rotationSlots?.find((candidate) =>
    candidate.roundIndex === roundIndex);
  if (!slot) {
    const out = assignment.sitOutSlots?.find((candidate) =>
      candidate.roundIndex === roundIndex);
    return out ? {headline, text: `${out.label}: you sit this one out.`} :
      null;
  }
  const people = (uids: readonly string[]) =>
    nameList(uids.flatMap((uid) => nameOf(uid) ?? []));
  const partner = people([slot.partnerUid ?? slot.peerUid]);
  const opponents = people(slot.opponentUids ?? []);
  const parts = [
    slot.courtIndex === undefined ? null : `Court ${slot.courtIndex + 1}`,
    partner && `with ${partner}`, opponents && `against ${opponents}`,
  ].filter(Boolean);
  return parts.length === 0 ? null :
    {headline, text: `${slot.label}: ${parts.join(", ")}.`};
}

/** The accounts one update names besides the guest's own. */
export function accountsNamedIn(assignment: EventSuccessAssignmentDocument,
  roundIndex: EventRunUpdateDocument["roundIndex"]): string[] {
  if (roundIndex === null) {
    return assignment.groupRotationSlots?.[0]?.peerUids ?? assignment.peerUids;
  }
  const slot = assignment.rotationSlots?.find((candidate) =>
    candidate.roundIndex === roundIndex);
  return slot ? [slot.partnerUid ?? slot.peerUid, ...slot.opponentUids ?? []] :
    [];
}

const NAMES_SHOWN = 4;

/** "Asha", "Asha and Dev", or "Asha, Dev, Mira, Noor and 3 more". */
function nameList(names: readonly string[]): string | null {
  const first = names.map(leadFirstName).filter((name) => name !== "there");
  if (first.length === 0) return null;
  const more = first.length - NAMES_SHOWN;
  const listed = more > 0 ?
    [...first.slice(0, NAMES_SHOWN), `${more} more`] : first;
  return listed.length === 1 ? listed[0] :
    `${listed.slice(0, -1).join(", ")} and ${listed.at(-1)}`;
}

function resourceLabel({resources}: EventContestDocument, id: string | null):
  string | null {
  return resources.find((resource) => resource.id === id)?.label ?? null;
}

function ordinal(place: number): string {
  const tens = place % 100;
  const suffix = tens >= 11 && tens <= 13 ? "th" :
    ["th", "st", "nd", "rd"][place % 10] ?? "th";
  return `${place}${suffix}`;
}
