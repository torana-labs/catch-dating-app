import {monthDay, monthDayTime, shortWeekday} from "@catch/web-data/dates";
import type {AdminQueueItem} from "../../../shared/types/adminTypes";
import {displayAdminCode, displayAdminQueueTitle} from "../../../shared/ui/adminPresentation";
import type {AccountAction} from "../api/accountSafetyRepository";
import type {SafetyTriageRow} from "../controllers/useSafetyTriageController";

/**
 * The rows of the Safety boards (AdminSafety, AdminSafetyActions): open
 * cases from every queue, including launch access, due soonest first; and
 * account actions with what they are, until when, and where they stand.
 */

export type SafetyCaseKind = "report" | "flag" | "event" | "access";
export type SafetyTone = "danger" | "warning" | "success" | "secondary";

export interface SafetyCaseRow {
  key: string;
  kind: SafetyCaseKind;
  targetPath: string;
  case: {title: string; subtitle: string};
  kindLabel: {label: string; tone: "neutral"};
  due: {text: string; tone?: SafetyTone};
  dueAtMs: number;
}

const HOUR = 3600_000;
const DAY = 24 * HOUR;
/** First look within 24 hours (Settings → Safety deadlines). */
const FIRST_LOOK_MS = 24 * HOUR;

const kindLabels: Record<SafetyCaseKind, string> = {
  report: "Report", flag: "Flag", event: "Event", access: "Access",
};

function kindFor(row: SafetyTriageRow): SafetyCaseKind {
  if (row.queueKind === "moderation") return "flag";
  if (row.queueKind === "event") return "event";
  return "report";
}

/** "Due in 2 hours", "Overdue by 1 day", "Due Mon". */
export function dueLabel(dueAtMs: number, nowMs: number):
  {text: string; tone?: SafetyTone} {
  const diff = dueAtMs - nowMs;
  if (diff < 0) {
    const late = -diff;
    return {text: late < DAY ?
      `Overdue by ${Math.max(1, Math.round(late / HOUR))}h` :
      `Overdue by ${Math.round(late / DAY)}d`, tone: "danger"};
  }
  if (diff < 6 * HOUR) {
    const hours = Math.max(1, Math.round(diff / HOUR));
    return {text: `Due in ${hours} hour${hours === 1 ? "" : "s"}`,
      tone: "danger"};
  }
  if (diff < DAY) return {text: "Due today", tone: "warning"};
  if (diff < 2 * DAY) return {text: "Due tomorrow"};
  return {text: `Due ${shortWeekday(dueAtMs, "Asia/Kolkata")}`};
}

function waitingLabel(createdMs: number, nowMs: number): string {
  const days = Math.floor((nowMs - createdMs) / DAY);
  if (days >= 1) return `Waiting ${days} day${days === 1 ? "" : "s"}`;
  const hours = Math.max(1, Math.floor((nowMs - createdMs) / HOUR));
  return `Waiting ${hours} hour${hours === 1 ? "" : "s"}`;
}

/** Every open case, due soonest first; access waits rather than falls due. */
export function safetyCaseRows(
  triage: readonly SafetyTriageRow[],
  access: readonly AdminQueueItem[],
  nowMs: number
): SafetyCaseRow[] {
  const cases = triage.map((row): SafetyCaseRow => {
    const kind = kindFor(row);
    const createdMs = row.createdAt ? Date.parse(row.createdAt) : nowMs;
    const dueAtMs = createdMs + FIRST_LOOK_MS;
    return {
      key: row.targetPath, kind, targetPath: row.targetPath,
      case: {title: displayAdminQueueTitle(row.title), subtitle: row.detail},
      kindLabel: {label: kindLabels[kind], tone: "neutral"},
      due: dueLabel(dueAtMs, nowMs), dueAtMs,
    };
  });
  const applications = access.map((row): SafetyCaseRow => {
    const createdMs = row.createdAt ? Date.parse(row.createdAt) : nowMs;
    return {
      key: `access:${row.targetPath}`, kind: "access", targetPath: row.targetPath,
      case: {title: row.title, subtitle: row.detail},
      kindLabel: {label: kindLabels.access, tone: "neutral"},
      due: {text: waitingLabel(createdMs, nowMs)},
      dueAtMs: createdMs + 7 * DAY,
    };
  });
  return [...cases, ...applications].sort((a, b) => a.dueAtMs - b.dueAtMs);
}

export function filterSafetyCases(
  rows: readonly SafetyCaseRow[],
  kind: SafetyCaseKind | "all",
  query: string
): SafetyCaseRow[] {
  const needle = query.trim().toLowerCase();
  return rows.filter((row) => (kind === "all" || row.kind === kind) &&
    (!needle || `${row.case.title} ${row.case.subtitle}`.toLowerCase()
      .includes(needle)));
}

export function safetyCaseCounts(rows: readonly SafetyCaseRow[]):
  Record<SafetyCaseKind | "all", number> {
  const count = (kind: SafetyCaseKind) =>
    rows.filter((row) => row.kind === kind).length;
  return {all: rows.length, report: count("report"), flag: count("flag"),
    event: count("event"), access: count("access")};
}

export interface AccountActionRow {
  key: string;
  who: {title: string; subtitle: string};
  action: {label: string; tone: "neutral"};
  until: string;
  state: {text: string; tone?: SafetyTone};
}

const actionNames: Record<AccountAction["kind"], string> = {
  warn: "Warning", restrict: "Restriction", suspend: "Suspension",
  ban: "Ban",
};

export function actionName(kind: AccountAction["kind"]): string {
  return actionNames[kind];
}

function dateLabel(ms: number): string {
  return monthDay(ms, "Asia/Kolkata");
}

/** Where an action stands: appealed, in force, or how it ended. */
export function actionState(action: AccountAction):
  {text: string; tone?: SafetyTone} {
  if (action.appeal?.status === "open") {
    return {text: "Appealed", tone: "warning"};
  }
  if (action.status === "lifted") return {text: "Lifted"};
  if (action.status === "expired") return {text: "Ended"};
  if (action.status === "replaced") return {text: "Reduced on appeal"};
  if (action.automatic) return {text: "Pending review", tone: "warning"};
  return {text: "In force"};
}

export function accountActionRows(actions: readonly AccountAction[]):
  AccountActionRow[] {
  return actions.map((action) => ({
    key: action.actionId,
    who: {
      title: action.displayName ?? action.uid,
      subtitle: action.automatic ?
        `${action.reasonLabel} · restricted automatically` :
        action.reasonLabel,
    },
    action: {label: actionNames[action.kind], tone: "neutral"},
    until: action.kind === "warn" ? "—" : action.endsAtMillis === null ?
      action.kind === "ban" ? "Permanent" : "Until lifted" :
      `Until ${dateLabel(action.endsAtMillis)}`,
    state: actionState(action),
  }));
}

/** The server's names for what a case holds. What isn't here is an id, kept for looking things up. */
const caseFieldLabels: Record<string, string> = {
  "Reason": "What for", "Flag type": "What for", "Category": "What for", "Source": "Where it happened",
  "Notes preview": "What they wrote", "Note preview": "What they wrote", "Context preview": "The words it is about",
  "SafeSearch": "What the picture check said", "Reviewed at": "Looked at",
};
const caseIdLabels: Record<string, string> = {
  "Reporter": "Who reported it", "Target user": "Who it is about", "Event": "Event", "Organizer": "Organizer",
  "Attendee": "Guest", "Feedback id": "Feedback", "Context id": "Where it was", "Message": "Message",
  "Guest response": "Their answer", "Assigned reviewer": "Given to",
};
const writtenByPeople = new Set(["Notes preview", "Note preview", "Context preview", "SafeSearch"]);

/** What a case says, in words, and the ids to look its people and places up by. */
export function caseFacts(fields: ReadonlyArray<{label: string; value: string}>):
  {facts: Array<{label: string; value: string}>; ids: Array<{label: string; value: string}>} {
  const facts = fields.filter(({label}) => label in caseFieldLabels).map(({label, value}) => ({
    label: caseFieldLabels[label],
    value: label === "Reviewed at" ? monthDayTime(value, "Asia/Kolkata") :
      writtenByPeople.has(label) ? value : displayAdminCode(value),
  }));
  const ids = fields.filter(({label}) => !(label in caseFieldLabels)).map(({label, value}) =>
    ({label: caseIdLabels[label] ?? label, value}));
  return {facts, ids};
}

/** The facts beside an action, in the board's order. */
export function accountActionFacts(action: AccountAction):
  Array<{label: string; value: string; tone?: SafetyTone}> {
  const decidedBy = action.decidedByRole === "system" ?
    "Automatically, on a severe report" :
    action.decidedByRole === "owner" ? "The owner" : "Ops";
  const facts: Array<{label: string; value: string; tone?: SafetyTone}> = [
    {label: "Action", value: `${actionNames[action.kind]} on ` +
      dateLabel(action.startsAtMillis)},
    {label: "Rule", value: action.reasonLabel},
    {label: "Decided by", value: decidedBy},
  ];
  if (action.kind === "suspend" || action.kind === "ban") {
    const {cancelled, needsOrganizer, failed} = action.bookings;
    facts.push({label: "Bookings", value: [`${cancelled} canceled`,
      needsOrganizer > 0 ? `${needsOrganizer} to ask the organizer about` : null,
      failed > 0 ? `${failed} we couldn't cancel` : null].filter(Boolean).join(" · "),
    tone: needsOrganizer > 0 || failed > 0 ? "warning" : undefined});
  }
  if (action.kind === "ban") {
    facts.push({label: "New accounts",
      value: action.blockedSignupAttempts === 0 ? "None tried" :
        `${action.blockedSignupAttempts} blocked`,
      tone: action.blockedSignupAttempts > 0 ? "danger" : undefined});
  }
  if (action.caseTargetPaths.length > 0) {
    facts.push({label: "Cases", value: String(action.caseTargetPaths.length)});
  }
  return facts;
}
