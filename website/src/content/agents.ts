import {brand} from "./brand.ts";

/** The agent consent page (/agents/connect/): a team member lets an outside AI agent act for one organizer. */
export const agentConnectCopy = {
  title: "Connect an agent",
  loading: "Loading this request…",
  signedOut: {
    lead: "Sign in with your phone number to choose what this agent can do.",
    action: "Sign in",
  },
  phoneNeeded: {
    lead: "Confirm your phone number with a code first.",
    action: "Confirm phone number",
  },
  request: {
    title: "{agent} wants to connect to {organizer}",
    lead: `This is the name the agent gave itself. ${brand.name} hasn't checked it. You'll return to {redirectHost}.`,
  },
  organizer: {
    title: "Organizer",
    owner: "You own it",
    host: "You're on the team",
  },
  scopes: "What it can do",
  actsAsYou: "It acts as you and can do only what you can.",
  providerTerms: "What it reads is stored and used under its provider's terms. Check its data settings.",
  allow: "Allow",
  cancel: "Cancel",
  decideFailed: "Your answer didn't go through. Try again.",
  noOrganizers: {
    title: "Set up your organizer",
    lead: "An agent works for an organizer you manage, and you don't have one yet. Set it up here, then choose what the agent can do.",
    name: "Organizer name",
    nameHint: "Harbor Lane Runners",
    nameRequired: "Enter your organizer's name.",
    city: "City",
    cityHint: "Choose a city",
    cityRequired: "Choose your city.",
    continue: "Continue",
    create: "Set up organizer",
    back: "Back",
  },
  newOrganizerProblems: {
    rateLimited: "That's a lot of tries in a short time. Wait a few minutes, then try again.",
    city: `${brand.name} isn't open for organizers in that city yet. Choose another city.`,
    severalOrganizers: `You already run more than one organizer. Choose one in the ${brand.stores.hostAppName} app, then connect again.`,
    failed: "Your organizer wasn't set up. Try again.",
  },
  expired: {
    title: "This request has expired",
    lead: "Go back to your agent and connect again.",
  },
  failed: "This request could not load. Try again.",
  retry: "Try again",
  answered: {
    title: "Returning to {agent}",
    lead: "If nothing opens, use the button. You can then close this page.",
    action: "Return to the agent",
  },
  unsafe: {
    title: "We can't return you to {agent}",
    lead: "The address it gave isn't safe to open. Close this page and connect again from an agent you trust.",
  },
} as const;

/** The Connected agents page (/host/agents/): the agents a team connected, and ending a connection. */
export const connectedAgentsCopy = {
  title: "Connected agents",
  lead: "AI agents your team connected. Each acts as the person who connected it.",
  approvals: {
    title: "Waiting for your approval",
    askedBy: "{agent} asked on {date}. Approve by {deadline}.",
    approve: "Approve and send",
    decline: "Decline",
    changed: "Something changed since your agent asked. Nothing was sent. Check the new version below.",
    declined: "Declined. Nothing was sent.",
    gone: "This request isn't waiting any more. It was answered, it expired or its agent was disconnected.",
    phoneNeeded: "Sign in with your phone number to approve this.",
    failed: "We couldn't confirm that. Try again. Your guests won't get it twice.",
    listFailed: "Requests from your agents could not load.",
  },
  activity: {
    show: "See activity",
    hide: "Hide activity",
    showFor: "See activity of {agent}",
    hideFor: "Hide activity of {agent}",
    title: "Last 30 days",
    today: "Today: {used}",
    loading: "Loading activity…",
    failed: "Activity could not load. Try again.",
    empty: "Nothing yet.",
    more: "Show more",
    people: "{count} people",
    onePerson: "1 person",
    files: "{count} files",
    oneFile: "1 file",
    other: "Used a tool",
  },
  organizer: "Organizer",
  loading: "Loading your agents…",
  signedOut: {
    title: "Sign in to see your agents",
    lead: "Use the phone number you manage your organizer with.",
    action: "Sign in",
  },
  noOrganizers: {
    title: "You don't manage an organizer yet",
    message: "Connected agents appear here once you manage an organizer.",
    action: `See ${brand.name} for hosts`,
  },
  failed: "Your agents could not load. Try again.",
  retry: "Try again",
  connectedByYou: "Connected by you on {date}",
  connectedByMember: "Connected by {member} on {date}",
  connectedByFormerMember: "Connected by a former team member on {date}",
  lastActive: "Last active {time}",
  disconnect: "Disconnect",
  disconnectAgent: "Disconnect {agent}",
  confirm: {
    title: "Disconnect {agent}?",
    message: "It loses access right away. To use it again, connect it again from the agent.",
    confirm: "Disconnect",
    cancel: "Keep connected",
  },
  disconnected: "{agent} is disconnected.",
  disconnectFailed: "{agent} could not be disconnected. Try again.",
  empty: {
    title: "No agents connected",
    message: "In your agent's settings, add a custom connector with this address:",
    address: `${brand.web.origin}/mcp`,
    copy: "Copy address",
    copied: "Address copied.",
    copyFailed: "Could not copy. Select the address and copy it.",
  },
} as const;

/** Stands in for a name the server sent empty. */
export const agentNameFallbacks = {
  agent: "Unnamed agent",
  organizer: "Unnamed organizer",
} as const;

/** What an agent did, by the command catalog's id (contracts/commands/catalog.json). */
export const agentActionLabels: Readonly<Record<string, string>> = {
  "event.draft": "Drafted an event",
  "promotion.create-kit": "Made tracked links",
  "guests.import-list": "Added a guest list",
  "message.event-update": "Wrote a message to guests",
  "approvals.status": "Checked its requests",
  "events.list": "Listed your events",
  "events.get": "Read an event",
  "attendance.get": "Read who came to an event",
  "people.search": "Searched your people",
  "people.get": "Read a person",
  "people.export": "Exported your people to a file",
  "forms.list": "Listed your forms",
  "forms.responses": "Read form answers",
  "forms.export": "Exported form answers to a file",
  "money.summary": "Read your sales",
  "billing.get": "Read your plan and bills",
};

export const agentOutcomeLabels = {
  done: "Done",
  previewed: "Previewed",
  saved: "Saved",
  refused: "Refused",
  failed: "Didn't work",
  asked: "Asked you",
  approved: "Approved",
  declined: "Declined",
} as const;
