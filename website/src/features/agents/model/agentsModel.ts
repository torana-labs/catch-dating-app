import {dateTime, monthDayTime, monthDayYear, type TimeZone} from "@catch/web-data/dates";
import {interpolateContent as fill} from "@content/interpolate";
import {brand} from "@content/brand";
import {agentActionLabels, agentConnectCopy, agentNameFallbacks, connectedAgentsCopy} from "../../../content/agents";
import type {
  GetAgentConnectionCallableResponse,
  ListAgentActivityCallableResponse,
  ListAgentApprovalsCallableResponse,
  ListAgentConnectionsCallableResponse,
} from "../../../shared/firebase/firebase";

/** The shapes come from the generated callable contracts, so a contract change fails the website typecheck. */
export type AgentConnection = GetAgentConnectionCallableResponse;
export type AgentScope = AgentConnection["scopes"][number];
export type AgentOrganizer = AgentConnection["organizers"][number];
export type ConnectedOrganizer = ListAgentConnectionsCallableResponse["organizers"][number];
export type ConnectedAgent = ConnectedOrganizer["agents"][number];

export type AgentApproval = ListAgentApprovalsCallableResponse["approvals"][number];
export type AgentActivityEntry = ListAgentActivityCallableResponse["entries"][number];

const requestIdPattern = /^[A-Za-z0-9_-]{22,64}$/u;

/** The request the agent's sign-in opened (?connect=), or null when the link holds none. */
export function connectionRequestId(search: string): string | null {
  const id = new URLSearchParams(search).get("connect");
  return id && requestIdPattern.test(id) ? id : null;
}

/**
 * A name somebody else chose, as page text. Characters that reorder the text
 * around them go, so an agent can't rewrite the sentence its name sits in, and
 * so do braces, which a copy template would read as its own token.
 */
export function shownName(name: string, fallback: string): string {
  return name.replace(/[\p{Cc}\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069{}]/gu, "").trim() || fallback;
}
export const agentName = (name: string) => shownName(name, agentNameFallbacks.agent);
export const organizerName = (name: string) => shownName(name, agentNameFallbacks.organizer);

/**
 * The scopes ticked now: the reader's own ticks and unticks first, then the
 * starting state, where one that covers contact details or money is unticked.
 */
export function tickedScopes(scopes: readonly AgentScope[], choices: Readonly<Record<string, boolean>>): string[] {
  return scopes.filter((scope) => choices[scope.id] ?? !scope.sensitive).map((scope) => scope.id);
}

/** The scopes this member may allow: what the server says they can do for this organizer themselves. */
export function offeredScopes(scopes: readonly AgentScope[], organizer: Pick<AgentOrganizer, "allowed"> | null): AgentScope[] {
  return scopes.filter((scope) => !organizer || organizer.allowed.includes(scope.id));
}

/** The organizer the agent will work for: the only one, or the one chosen; null until then. */
export function chosenOrganizer(organizers: readonly AgentOrganizer[], chosen: string | null): AgentOrganizer | null {
  if (organizers.length === 1) return organizers[0];
  return organizers.find((organizer) => organizer.organizerId === chosen) ?? null;
}

// The same schemes the server refuses when an agent registers its address (platform/agentAccess/oauth.ts).
const unsafeSchemes: ReadonlySet<string> = new Set(["javascript:", "data:", "vbscript:", "blob:", "file:", "about:", "ftp:",
  "ws:", "wss:"]);

/** Whether the browser may be sent to the agent's address: a website, this computer or an app's own scheme. */
export function safeRedirect(url: string): boolean {
  try {
    return !unsafeSchemes.has(new URL(url).protocol);
  } catch {
    return false;
  }
}

/** Why a call was refused, from the callable's code and reason. */
export type AgentRefusal = "phone" | "expired" | "failed";
export function agentRefusal(error: unknown): AgentRefusal {
  const {code, details} = (error ?? {}) as {code?: unknown; details?: {reason?: unknown} | null};
  const name = typeof code === "string" ? code.replace(/^functions\//u, "") : "";
  if (name === "unauthenticated" || details?.reason === "phone_not_verified") return "phone";
  // A request that is gone, out of time or already answered; the server words all three the same.
  return name === "not-found" || details?.reason === "connection_closed" ? "expired" : "failed";
}

export function requestTitle(connection: AgentConnection, organizer: AgentOrganizer | null): string {
  return fill(agentConnectCopy.request.title, {agent: agentName(connection.clientName),
    organizer: organizer ? organizerName(organizer.name) : brand.name});
}
export function requestLead(connection: AgentConnection): string {
  return fill(agentConnectCopy.request.lead, {redirectHost: shownName(connection.redirectHost, agentName(connection.clientName))});
}

/** In the reader's own time zone unless it is given one: 12 Dec 2026. */
export const dayLabel = (iso: string, timeZone?: TimeZone): string => monthDayYear(iso, timeZone);

export function connectedByLabel(agent: ConnectedAgent, timeZone?: string): string {
  const date = dayLabel(agent.connectedAt, timeZone);
  if (agent.mine) return fill(connectedAgentsCopy.connectedByYou, {date});
  const member = agent.memberName ? shownName(agent.memberName, "") : "";
  return member ? fill(connectedAgentsCopy.connectedByMember, {member, date}) :
    fill(connectedAgentsCopy.connectedByFormerMember, {date});
}

/** The list without one agent, once it is disconnected. */
export function withoutAgent(list: ListAgentConnectionsCallableResponse, organizerId: string, connectionId: string):
  ListAgentConnectionsCallableResponse {
  return {...list, organizers: list.organizers.map((organizer) => organizer.organizerId !== organizerId ? organizer :
    {...organizer, agents: organizer.agents.filter((agent) => agent.connectionId !== connectionId)})};
}

/** The list with what one agent may now do. */
export function withScopes(list: ListAgentConnectionsCallableResponse, connectionId: string, scopes: AgentScope[]):
  ListAgentConnectionsCallableResponse {
  return {...list, organizers: list.organizers.map((organizer) => ({...organizer,
    agents: organizer.agents.map((agent) => agent.connectionId === connectionId ? {...agent, scopes} : agent)}))};
}

/** 12 Dec 2026 · 3:04 PM, for a list of what happened. */
export const momentLabel = (iso: string, timeZone?: TimeZone): string => dateTime(iso, timeZone);

/** 12 Dec, 3:04 PM, for a deadline inside a sentence. */
export const deadlineLabel = (iso: string, timeZone?: TimeZone): string => monthDayTime(iso, timeZone);

/** The approval a link names (?approval=), or null when it holds none. */
export function linkedApprovalId(search: string): string | null {
  const id = new URLSearchParams(search).get("approval");
  return id && /^ap_[A-Za-z0-9_-]{24}$/u.test(id) ? id : null;
}

/** One entry as a row: what the agent did, and how many people that covered. */
export function activityLabel(entry: AgentActivityEntry): {title: string; people: string | null} {
  const words = connectedAgentsCopy.activity;
  return {title: agentActionLabels[entry.action] ?? words.other,
    people: entry.people === 0 ? null : counted(entry.people, words.onePerson, words.people)};
}

const counted = (count: number, one: string, many: string) =>
  count === 1 ? one : fill(many, {count: count.toLocaleString("en-US")});

/** What an agent has used today, as "Today: 48 people · 1 file". */
export function usedTodayLabel({people, exports}: {people: number; exports: number}): string {
  const words = connectedAgentsCopy.activity;
  return fill(words.today, {used: [counted(people, words.onePerson, words.people),
    ...(exports ? [counted(exports, words.oneFile, words.files)] : [])].join(" · ")});
}

/**
 * What to tell a person whose answer was refused. The command words its own
 * refusals; anything else may have been cut off, and trying again is safe.
 */
export function approvalProblem(error: unknown): {gone: boolean; message: string} {
  const words = connectedAgentsCopy.approvals;
  const {code, details, message} = (error ?? {}) as {code?: unknown; details?: {reason?: unknown} | null; message?: unknown};
  const name = typeof code === "string" ? code.replace(/^functions\//u, "") : "";
  if (name === "not-found") return {gone: true, message: words.gone};
  if (name === "unauthenticated" || details?.reason === "phone_not_verified") return {gone: false, message: words.phoneNeeded};
  const worded = typeof details?.reason === "string" && typeof message === "string" && message !== "";
  return {gone: false, message: worded ? message : words.failed};
}
