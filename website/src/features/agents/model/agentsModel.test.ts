import catalog from "../../../../../contracts/commands/catalog.json";
import {agentActionLabels} from "../../../content/agents";
import {brand} from "../../../content/brand";
import {expect, it} from "vitest";
import {
  agentRefusal,
  connectedByLabel,
  dayLabel,
  deadlineLabel,
  linkedApprovalId,
  momentLabel,
  connectionRequestId,
  requestLead,
  requestTitle,
  safeRedirect,
  offeredScopes,
  shownName,
  tickedScopes,
  usedTodayLabel,
  type AgentConnection,
  type ConnectedAgent,
} from "./agentsModel";

const scope = (id: string, title: string, description: string, sensitive: boolean) =>
  ({id, title, description, sensitive});
const scopes = [
  scope("events:read", "See events", "Dates and places.", false),
  scope("guests:read", "See guests", "Names and phone numbers.", true),
];
const connection: AgentConnection = {requestId: "synthetic-request-000001", clientName: "Example Agent",
  redirectHost: "agent.example", expiresAt: "2026-12-22T10:10:00Z", scopes, organizers: []};
const agent: ConnectedAgent = {connectionId: "synthetic-connection-0001", agentName: "Example Agent", memberName: "Asha Rao",
  mine: false, blocked: false, scopes, connectedAt: "2026-12-12T09:00:00Z", lastActiveAt: "2026-12-22T15:40:00Z"};

it("reads the request id from the link and refuses anything else", () => {
  expect(connectionRequestId("?connect=synthetic-request-000001")).toBe("synthetic-request-000001");
  for (const search of ["", "?connect=", "?connect=short", "?connect=synthetic/request/000001"]) {
    expect(connectionRequestId(search)).toBeNull();
  }
});

it("starts sensitive scopes unticked and keeps every choice the reader made", () => {
  expect(tickedScopes(scopes, {})).toEqual(["events:read"]);
  expect(tickedScopes(scopes, {"guests:read": true})).toEqual(["events:read", "guests:read"]);
  expect(tickedScopes(scopes, {"events:read": false})).toEqual([]);
});

it("offers a member only what the server says they can allow", () => {
  const ids = (allowed?: string[]) => offeredScopes(scopes, allowed ? {allowed} : null).map((item) => item.id);
  expect(ids(["events:read", "guests:read", "money:read"])).toEqual(["events:read", "guests:read"]);
  expect(ids(["events:read"])).toEqual(["events:read"]);
  expect(ids([])).toEqual([]);
  // Several organizers and none chosen yet: the choice decides.
  expect(ids()).toEqual(["events:read", "guests:read"]);
});

it("returns to websites, this computer and app schemes, never to a script, a data or a file address", () => {
  for (const url of ["https://agent.example/callback?code=synthetic", "http://localhost:8123/callback", "exampleagent://callback"]) {
    expect(safeRedirect(url)).toBe(true);
  }
  for (const url of ["javascript:alert(1)", " JavaScript:alert(1)", "java\nscript:alert(1)", "data:text/html,x",
    "vbscript:x", "blob:https://agent.example/x", "file:///etc/hosts", "/callback", ""]) {
    expect(safeRedirect(url), url).toBe(false);
  }
});

it("tells a missing phone from a request that is over", () => {
  expect(agentRefusal({code: "functions/failed-precondition", details: {reason: "phone_not_verified"}})).toBe("phone");
  expect(agentRefusal({code: "functions/unauthenticated"})).toBe("phone");
  expect(agentRefusal({code: "functions/not-found"})).toBe("expired");
  expect(agentRefusal({code: "functions/failed-precondition", details: {reason: "connection_closed"}})).toBe("expired");
  expect(agentRefusal({code: "functions/failed-precondition"})).toBe("failed");
  expect(agentRefusal({code: "functions/unavailable"})).toBe("failed");
  expect(agentRefusal(new Error("offline"))).toBe("failed");
});

it("prints names the agent chose without letting them change the page's words", () => {
  expect(shownName("Example\u202E Agent", "x")).toBe("Example Agent");
  expect(shownName("  ", "Unnamed agent")).toBe("Unnamed agent");
  // Braces would read as a copy template's own token and throw.
  expect(requestTitle({...connection, clientName: "{organizer}"}, null)).toBe(`organizer wants to connect to ${brand.name}`);
  expect(requestLead({...connection, redirectHost: "{agent}"})).toContain("You'll return to agent.");
});

it("says who connected an agent and when it was last active", () => {
  expect(connectedByLabel(agent, "UTC")).toBe("Connected by Asha Rao on 12 Dec 2026");
  expect(connectedByLabel({...agent, mine: true}, "UTC")).toBe("Connected by you on 12 Dec 2026");
  expect(connectedByLabel({...agent, memberName: null}, "UTC")).toBe("Connected by a former team member on 12 Dec 2026");
  expect(dayLabel(agent.lastActiveAt, "UTC")).toBe("22 Dec 2026");
});

it("every tool an agent may use has a plain name in its activity", () => {
  const ids = [...catalog.commands.filter((command) => command.surfaces.includes("agent")).map((command) => command.commandId),
    ...catalog.commands.flatMap((command) => "approvedBy" in command && command.approvedBy ? [command.approvedBy] : []),
    // Activity from before event.plan still names event.draft.
    ...catalog.reads.map((read) => read.readId), "approvals.status", "feature.request", "event.draft"];
  expect(Object.keys(agentActionLabels).sort()).toEqual(ids.sort());
});

it("only a well-formed approval link names a request", () => {
  expect(linkedApprovalId("?approval=ap_synthetic000000000000001")).toBe("ap_synthetic000000000000001");
  for (const search of ["", "?approval=", "?approval=ap_short", "?approval=ap_synthetic00000000000/001"]) {
    expect(linkedApprovalId(search)).toBeNull();
  }
});

it("counts what an agent used today in words", () => {
  expect(usedTodayLabel({people: 1, exports: 0})).toBe("Today: 1 person");
  expect(usedTodayLabel({people: 1200, exports: 1})).toBe("Today: 1,200 people · 1 file");
});

it("a deadline shows its time in the reader's time zone", () => {
  expect(deadlineLabel("2026-12-23T10:05:00Z", "Asia/Kolkata")).toBe("23 Dec, 3:35 PM");
  expect(momentLabel("2026-12-23T10:05:00Z", "Asia/Kolkata")).toBe("23 Dec 2026 · 3:35 PM");
});
