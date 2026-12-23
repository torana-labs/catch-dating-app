import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, within} from "storybook/test";
import {agentConnectCopy, connectedAgentsCopy} from "../content/agents";
import {AgentConnectView} from "../features/agents/AgentConnectPage";
import type {AgentConnection, AgentScope, ConnectedOrganizer} from "../features/agents/agentsModel";
import {ConnectedAgentsView} from "../features/agents/ConnectedAgentsPage";
import type {AgentConnectController} from "../features/agents/useAgentConnectController";
import type {NewOrganizerController} from "../features/agents/useNewOrganizerController";
import type {ConnectedAgentsController} from "../features/agents/useConnectedAgentsController";

// The agent consent page (/agents/connect/) and the connected agents
// (/host/agents/): drawn from the system (no board) and reviewed at the
// phone's 390 and a desktop's 1280. Every name is fictional.
const noop = () => undefined;
const harbor = {organizerId: "harbor", name: "Harbor Lane Runners", role: "owner"} as const;
const lantern = {organizerId: "lantern", name: "Lantern Lane", role: "host"} as const;
const scopes: AgentScope[] = [
  {id: "events:read", title: "See your events", description: "Dates, places, descriptions and how full each one is.", sensitive: false},
  {id: "guests:read", title: "See your guests", description: "Names, phone numbers and answers of people who booked.", sensitive: true},
  {id: "events:write", title: "Draft event changes", description: "Private drafts that you review and publish yourself.", sensitive: false},
];
const connection: AgentConnection = {requestId: "synthetic-request-000001", clientName: "Example Agent",
  redirectHost: "agent.example", expiresAt: "2026-12-22T10:10:00Z", scopes, organizers: [harbor]};

const newOrganizer: NewOrganizerController = {name: "", setName: noop, cityId: null, setCity: noop, missing: {name: false, city: false},
  summary: null, busy: false, problem: null, review: noop, back: noop, create: noop};
const connect: AgentConnectController = {
  newOrganizer,
  phase: "ready", connection, organizer: harbor, chooseOrganizer: noop, ticked: ["events:read", "events:write"], tick: noop,
  canAllow: true, deciding: null, decideFailed: false, allow: noop, cancel: noop, returnToAgent: noop, refresh: noop,
};
const team: ConnectedOrganizer = {...harbor, agents: [
  {connectionId: "synthetic-connection-0001", agentName: "Example Agent", memberName: "Asha Rao", mine: true, scopes,
    connectedAt: "2026-12-12T09:00:00Z", lastActiveAt: "2026-12-22T10:10:00Z"},
  {connectionId: "synthetic-connection-0002", agentName: "Sample Helper for Weekend Schedules", memberName: "Kabir Sen", mine: false,
    scopes: scopes.slice(0, 1), connectedAt: "2026-11-30T09:00:00Z", lastActiveAt: "2026-12-19T06:25:00Z"},
  {connectionId: "synthetic-connection-0003", agentName: "Sample Notes", memberName: null, mine: false,
    scopes: scopes.slice(0, 1), connectedAt: "2026-11-02T09:00:00Z", lastActiveAt: "2026-11-20T06:25:00Z"},
]};
const agents: ConnectedAgentsController = {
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
const agentsStates = ["signed-out", "loading", "agents", "several-organizers", "confirm", "disconnected", "empty", "no-organizers",
  "failed"];

/** One organizer: chosen silently. The scope with phone numbers starts unticked. */
export const Connect: Story = {
  parameters: {catchRoute: {id: "agent_connect", path: "/agents/connect/", reviewStates: connectStates,
    stateCoverage: {storybook: connectStates, manual: []}}},
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: "Example Agent wants to connect to Harbor Lane Runners"})).toBeVisible();
    await expect(canvas.getByRole("checkbox", {name: "See your guests"})).not.toBeChecked();
    await expect(canvas.getByRole("button", {name: agentConnectCopy.allow})).toBeEnabled();
  },
};
export const ConnectDesktop: Story = {...desktop};
export const ConnectSeveralOrganizers: Story = {args: {connection: {...connection, organizers: [harbor, lantern]}, organizer: null,
  canAllow: false}};
export const ConnectSeveralOrganizersDesktop: Story = {...desktop, args: ConnectSeveralOrganizers.args};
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
