import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, within} from "storybook/test";
import catalog from "../../../contracts/commands/catalog.json";
import {agentConnectCopy, connectedAgentsCopy} from "../content/agents";
import {AgentConnectView} from "../features/agents/ui/AgentConnectPage";
import {offeredScopes, type AgentApproval, type AgentConnection, type AgentOrganizer, type AgentScope, type ConnectedOrganizer}
  from "../features/agents/model/agentsModel";
import {ConnectedAgentsView} from "../features/agents/ui/ConnectedAgentsPage";
import type {AgentAccessController} from "../features/agents/controllers/useAgentAccessController";
import type {AgentActivityController} from "../features/agents/controllers/useAgentActivityController";
import type {AgentApprovalsController} from "../features/agents/controllers/useAgentApprovalsController";
import type {AgentConnectController} from "../features/agents/controllers/useAgentConnectController";
import type {NewOrganizerController} from "../features/agents/controllers/useNewOrganizerController";
import type {ConnectedAgentsController} from "../features/agents/controllers/useConnectedAgentsController";

// The agent consent page (/agents/connect/) and the connected agents
// (/host/agents/): drawn from the system (no board) and reviewed at the
// phone's 390 and a desktop's 1280. Every name is fictional.
const noop = () => undefined;
/** Every scope there is, in the catalog's order: the longest list a member can be asked. */
const scopes: AgentScope[] = Object.entries(catalog.scopes).map(([id, scope]) =>
  ({id, ...scope}));
const harbor: AgentOrganizer = {organizerId: "harbor", name: "Harbor Lane Runners", role: "owner", allowed: scopes.map((scope) => scope.id)};
const lantern: AgentOrganizer = {organizerId: "lantern", name: "Lantern Lane", role: "host",
  allowed: harbor.allowed.filter((id) => id !== "money:read" && id !== "billing:read")};
const connection: AgentConnection = {requestId: "synthetic-request-000001", clientName: "Example Agent",
  redirectHost: "agent.example", expiresAt: "2026-12-22T10:10:00Z", scopes, organizers: [harbor]};

const newOrganizer: NewOrganizerController = {name: "", setName: noop, cityId: null, setCity: noop, missing: {name: false, city: false},
  summary: null, busy: false, problem: null, review: noop, back: noop, create: noop};
const connect: AgentConnectController = {
  newOrganizer,
  phase: "ready", connection, organizer: harbor, scopes, chooseOrganizer: noop, ticked: scopes.filter((scope) => !scope.sensitive).map((scope) => scope.id), tick: noop,
  canAllow: true, deciding: null, decideFailed: false, allow: noop, cancel: noop, returnToAgent: noop, refresh: noop,
};
const team: ConnectedOrganizer = {...harbor, agents: [
  {connectionId: "synthetic-connection-0001", agentName: "Example Agent", memberName: "Asha Rao", mine: true, blocked: false, scopes,
    connectedAt: "2026-12-12T09:00:00Z", lastActiveAt: "2026-12-22T10:10:00Z"},
  {connectionId: "synthetic-connection-0002", agentName: "Sample Helper for Weekend Schedules", memberName: "Kabir Sen", mine: false, blocked: false,
    scopes: scopes.slice(1, 3), connectedAt: "2026-11-30T09:00:00Z", lastActiveAt: "2026-12-19T06:25:00Z"},
  {connectionId: "synthetic-connection-0003", agentName: "Sample Notes", memberName: null, mine: false, blocked: false,
    scopes: scopes.slice(1, 3), connectedAt: "2026-11-02T09:00:00Z", lastActiveAt: "2026-11-20T06:25:00Z"},
]};
const approval: AgentApproval = {approvalId: "ap_synthetic000000000000001", organizerId: harbor.organizerId, agentName: "Example Agent",
  commandId: "message.event-update", status: "pending", previewHash: "0".repeat(64), requestedAt: "2026-12-22T10:05:00Z",
  approveBy: "2026-12-23T10:05:00Z", summary: {headline: "Update to 24 booked guests for Sunday Harbor Run", lines: [
    "Title: Update from Harbor Lane Runners",
    "Text: We start at 7:00 AM tomorrow, 30 minutes earlier.\nMeet at the north gate and bring water.",
    "Each guest gets a notice in the app. About 18 also get a push.",
    "2 entries on your guest list can't get it in the app.",
    "Nothing is sent until you approve it."]}};
const approvals: AgentApprovalsController = {approvals: [], listFailed: false, decide: noop, deciding: null, outcome: null};
const activity: AgentActivityController = {openId: null, toggle: noop, phase: "ready", today: {people: 0, exports: 0}, entries: [],
  showMore: null, loadingMore: false, retry: noop};
const access: AgentAccessController = {agent: null, scopes, ticked: scopes.filter((scope) => !scope.sensitive).map((scope) => scope.id),
  tick: noop, open: noop, close: noop, save: noop, saving: false, failed: false, saved: null};
const agents: ConnectedAgentsController = {
  approvals, activity, access,
  phase: "ready", organizers: [team], organizer: team, selectOrganizer: noop, confirming: null, askDisconnect: noop, keep: noop,
  disconnect: noop, disconnecting: false, result: null, copied: null, copyAddress: noop, refresh: noop,
};

const viewports = {
  agentPhone: {name: "Agent access · phone 390", styles: {width: "390px", height: "900px"}, type: "mobile"},
  agentDesktop: {name: "Agent access · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
} as const;
const desktop = {globals: {viewport: {value: "agentDesktop", isRotated: false}}};

const meta = {
  title: "Marketing Website/Agent Access",
  component: AgentConnectView,
  parameters: {viewport: {options: viewports}},
  globals: {viewport: {value: "agentPhone", isRotated: false}},
  args: connect,
} satisfies Meta<typeof AgentConnectView>;
export default meta;
type Story = StoryObj<typeof meta>;

const connectStates = ["signed-out", "phone-needed", "loading", "one-organizer", "several-organizers", "no-organizers", "expired",
  "failed", "answered", "unsafe"];
const agentsStates = ["signed-out", "loading", "agents", "several-organizers", "approval", "approval-changed", "approval-sent",
  "activity", "confirm", "disconnected", "empty", "no-organizers", "failed"];

/** One organizer: chosen silently. The scope with phone numbers starts unticked. */
export const Connect: Story = {
  parameters: {catchRoute: {id: "agent_connect", path: "/agents/connect/", reviewStates: connectStates,
    stateCoverage: {storybook: connectStates, manual: []}}},
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: "Example Agent wants to connect to Harbor Lane Runners"})).toBeVisible();
    await expect(canvas.getByRole("checkbox", {name: "See phone numbers and emails"})).not.toBeChecked();
    await expect(canvas.getByRole("button", {name: agentConnectCopy.allow})).toBeEnabled();
  },
};
export const ConnectDesktop: Story = {...desktop};
export const ConnectSeveralOrganizers: Story = {args: {connection: {...connection, organizers: [harbor, lantern]}, organizer: null,
  canAllow: false}};
export const ConnectSeveralOrganizersDesktop: Story = {...desktop, args: ConnectSeveralOrganizers.args};
const memberScopes = offeredScopes(scopes, lantern);
/** A host the owner hasn't let see sales: that and the bills aren't theirs to allow, and the page says so. */
export const ConnectNotTheOwner: Story = {args: {connection: {...connection, organizers: [lantern]}, organizer: lantern, scopes: memberScopes}};
export const ConnectNothingToAllow: Story = {args: {...ConnectNotTheOwner.args, scopes: [], ticked: [], canAllow: false,
  connection: {...connection, organizers: [lantern], scopes: scopes.filter((scope) => !lantern.allowed.includes(scope.id))}}};
export const ConnectSending: Story = {args: {deciding: "approve", canAllow: false}};
export const ConnectAnswerFailed: Story = {args: {decideFailed: true}};
export const ConnectSignedOut: Story = {args: {phase: "signedOut", connection: null, organizer: null}};
export const ConnectPhoneNeeded: Story = {args: {phase: "phoneNeeded", connection: null, organizer: null}};
export const ConnectLoading: Story = {args: {phase: "loading", connection: null, organizer: null}};
export const ConnectNoOrganizers: Story = {args: {phase: "noOrganizers", connection: {...connection, organizers: []}, organizer: null}};
export const ConnectNoOrganizersDesktop: Story = {...desktop, args: ConnectNoOrganizers.args};
export const ConnectNewOrganizerProblem: Story = {args: {...ConnectNoOrganizers.args, newOrganizer: {...newOrganizer,
  missing: {name: true, city: true}, problem: "rateLimited"}}};
/** What will be set up, in the workspace.ensure command's words. */
export const ConnectNewOrganizerReview: Story = {args: {...ConnectNoOrganizers.args, newOrganizer: {...newOrganizer,
  name: harbor.name, summary: {headline: "This creates your private organizer profile \"Harbor Lane Runners\" in Mumbai.",
    lines: ["Only you can see it until you publish it.", "If you don't use it, we remove it after 30 days."]}}}};
export const ConnectExpired: Story = {args: {phase: "expired", connection: null, organizer: null}};
export const ConnectFailed: Story = {args: {phase: "failed", connection: null, organizer: null}};
export const ConnectAnswered: Story = {args: {phase: "answered"}};
export const ConnectUnsafe: Story = {args: {phase: "unsafe"}};

/** A team's agents, as the organizer's owner sees them. */
export const Agents: Story = {
  parameters: {catchRoute: {id: "host_agents", path: "/host/agents/", reviewStates: agentsStates,
    stateCoverage: {storybook: agentsStates, manual: []}}},
  render: () => <ConnectedAgentsView {...agents} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: connectedAgentsCopy.title})).toBeVisible();
    await expect(canvas.getByRole("button", {name: "Disconnect Example Agent"})).toBeEnabled();
  },
};
export const AgentsDesktop: Story = {...desktop, render: Agents.render};
export const AgentsSeveralOrganizers: Story = {render: () => <ConnectedAgentsView {...agents}
  organizers={[team, {...lantern, agents: []}]} />};
/** An agent asks to message guests: the exact text and count, before anything is sent. */
export const AgentsApproval: Story = {
  render: () => <ConnectedAgentsView {...agents} approvals={{...approvals, approvals: [approval]}} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 3, name: approval.summary.headline})).toBeVisible();
    await expect(canvas.getByRole("button", {name: connectedAgentsCopy.approvals.approve})).toBeEnabled();
  },
};
export const AgentsApprovalDesktop: Story = {...desktop, render: AgentsApproval.render};
export const AgentsApprovalChanged: Story = {render: () => <ConnectedAgentsView {...agents} approvals={{...approvals,
  approvals: [{...approval, summary: {...approval.summary, headline: "Update to 25 booked guests for Sunday Harbor Run"}}],
  outcome: {ok: false, lines: [connectedAgentsCopy.approvals.changed]}}} />};
export const AgentsApprovalSent: Story = {render: () => <ConnectedAgentsView {...agents} approvals={{...approvals, outcome: {ok: true,
  lines: ["Update sent to 24 booked guests for Sunday Harbor Run", "24 got the notice in the app. 18 also got a push."]}}} />};
export const AgentsActivity: Story = {render: () => <ConnectedAgentsView {...agents} activity={{...activity,
  openId: team.agents[0].connectionId, today: {people: 48, exports: 1}, showMore: noop, entries: [
    {activityId: "one", action: "message.event-update", outcome: "asked", people: 0, files: 0, at: "2026-12-22T10:05:00Z"},
    {activityId: "two", action: "people.export", outcome: "done", people: 0, files: 1, at: "2026-12-22T09:50:00Z"},
    {activityId: "three", action: "attendance.get", outcome: "done", people: 48, files: 0, at: "2026-12-22T09:48:00Z"},
    {activityId: "four", action: "money.summary", outcome: "refused", people: 0, files: 0, at: "2026-12-21T18:02:00Z"}]}} />};
export const AgentsActivityDesktop: Story = {...desktop, render: AgentsActivity.render};
/** What an agent may do changes while it stays connected. */
export const AgentsChangeAccess: Story = {
  render: () => <ConnectedAgentsView {...agents} access={{...access, agent: team.agents[0]}} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("checkbox", {name: "See phone numbers and emails"})).not.toBeChecked();
    await expect(canvas.getByRole("button", {name: connectedAgentsCopy.change.save})).toBeEnabled();
  },
};
export const AgentsChangeAccessDesktop: Story = {...desktop, render: AgentsChangeAccess.render};
export const AgentsChangeAccessFailed: Story = {render: () => <ConnectedAgentsView {...agents}
  access={{...access, agent: team.agents[0], failed: true}} />};
export const AgentsAccessSaved: Story = {render: () => <ConnectedAgentsView {...agents} access={{...access, saved: "Example Agent"}} />};
export const AgentsBlocked: Story = {render: () => <ConnectedAgentsView {...agents}
  organizer={{...team, agents: [{...team.agents[0], blocked: true}, ...team.agents.slice(1)]}} />};
export const AgentsConfirm: Story = {render: () => <ConnectedAgentsView {...agents} confirming={team.agents[0]} />};
export const AgentsDisconnected: Story = {render: () => <ConnectedAgentsView {...agents}
  organizer={{...team, agents: team.agents.slice(1)}} result={{agent: "Example Agent", ok: true}} />};
export const AgentsDisconnectFailed: Story = {render: () => <ConnectedAgentsView {...agents} result={{agent: "Example Agent", ok: false}} />};
export const AgentsEmpty: Story = {render: () => <ConnectedAgentsView {...agents} organizer={{...team, agents: []}} />};
export const AgentsEmptyDesktop: Story = {...desktop, render: AgentsEmpty.render};
export const AgentsSignedOut: Story = {render: () => <ConnectedAgentsView {...agents} organizer={null} organizers={[]} phase="signedOut" />};
export const AgentsLoading: Story = {render: () => <ConnectedAgentsView {...agents} organizer={null} organizers={[]} phase="loading" />};
export const AgentsNoOrganizers: Story = {render: () => <ConnectedAgentsView {...agents} organizer={null} organizers={[]}
  phase="noOrganizers" />};
export const AgentsFailed: Story = {render: () => <ConnectedAgentsView {...agents} organizer={null} organizers={[]} phase="failed" />};
