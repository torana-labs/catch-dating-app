import {brand} from "@catch/brand";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchPaneLayout} from "@catch/web-ui";
import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {sampleNominations} from "../features/sales/api/myNominationsRepository";
import type {SalesApproval} from "../features/sales/api/salesApprovalsRepository";
import type {DraftSummary, IntelligenceApi} from "../features/sales/model/salesIntelligenceTypes";
import type {SalesInHandOutreach} from "../features/sales/api/salesRepository";
import type {SalesAccountDetail, SalesEvidence, SalesOpportunity, SalesTask} from "../features/sales/model/salesTypes";
import {dealColumn, dealColumns} from "../features/sales/model/salesLabels";
import type {SalesApprovalsController} from "../features/sales/controllers/useSalesApprovalsController";
import type {SalesOutreachController} from "../features/sales/controllers/useSalesOutreachController";
import {MyNominationsScreen} from "../features/sales/ui/MyNominationsScreen";
import {SalesDealsScreen} from "../features/sales/ui/SalesDealsScreen";
import {SalesHostCommercialWorkspace, type SalesHostCommercialModel} from "../features/sales/ui/SalesHostCommercialWorkspace";
import {SalesHostsScreen} from "../features/sales/ui/SalesHostsScreen";
import {SalesIntelligenceWorkspace} from "../features/sales/ui/SalesIntelligenceWorkspace";
import {SalesMessagesScreen} from "../features/sales/ui/SalesMessagesScreen";
import {SalesTodayScreen} from "../features/sales/ui/SalesTodayScreen";

const meta = {
  title: "Admin Dashboard/Sales",
  parameters: {catchComponentRegistry: {path: "design/admin/components.json"}},
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

const now = Date.parse("2026-11-01T06:30:00.000Z");
const pinClock = () => {
  const realNow = Date.now;
  Date.now = () => now;
  return () => { Date.now = realNow; };
};
const noop = () => undefined;
const done = async () => true;
const iso = (days: number) => new Date(now + days * 86_400_000).toISOString();

const hosts: Array<[string, string]> = [["harbor", "Quayside Supper Club"], ["seaside", "Seaside Sessions"], ["northside", "Northside Walks"],
  ["sunday", "The Saffron Table"], ["moonmoth", "Moonmoth"]];
const names = new Map(hosts);
const tasks: SalesTask[] = [
  {taskId: "t1", organizerId: "harbor", kind: "reply", title: "Reply to their enquiry", dueAt: iso(-1), ownerUid: "riya", status: "open", revision: 1},
  {taskId: "t2", organizerId: "seaside", kind: "follow_up", title: "Follow up on the demo link", dueAt: iso(0), ownerUid: "riya", status: "open", revision: 1},
  {taskId: "t3", organizerId: "northside", kind: "research", title: "Review research: 2 sources", dueAt: iso(0), ownerUid: "riya", status: "open", revision: 1},
  {taskId: "t4", organizerId: "moonmoth", kind: "follow_up", title: "Send the claim link", dueAt: iso(2), ownerUid: "riya", status: "open", revision: 1},
  {taskId: "t5", organizerId: "sunday", kind: "pilot", title: "Pilot check-in: week 2 of 4", dueAt: iso(3), ownerUid: "riya", status: "open", revision: 1},
];
const harbor: SalesAccountDetail = {
  account: {organizerId: "harbor", revision: 2, researchStatus: "qualified",
    summary: "Board games and quiz nights for 20–40 people. Sells tickets by UPI today; wants a booking page and a waitlist."},
  organizerSummary: {name: "Quayside Supper Club", city: "Mumbai", appVisibility: "hidden", claimStatus: "unclaimed"},
  activities: [{activityId: "a1", type: "note", occurredAt: iso(-2), note: "Enquiry from the host website"},
    {activityId: "a2", type: "call", occurredAt: iso(-1), note: "Kavya wants a demo next week"}],
  opportunities: [{opportunityId: "o1", organizerId: "harbor", motion: "first_workflow_pilot", stage: "in_conversation", ownerUid: "riya",
    nextStep: "Demo call with Kavya", nextStepAt: iso(4), revision: 1}],
  tasks: [tasks[0]!],
};

const trackedLink = "https://example.com/go/Ab3dEf6hIj9k";
const approvals: SalesApproval[] = [["harbor", "quaysidesupper", "You host a quiz night twice a month in Bandra."],
  ["seaside", "seaside.sessions", "Your last beach concert had a waitlist."], ["northside", "northside.walks", "You run guided walks most Sundays."]]
  .map(([organizerId, recipient, claim], index) => {
    const text = `${claim}\n\nWould a page that takes bookings and keeps a waitlist help with the next one?`;
    return {draftId: `draft-${index}`, organizerId: organizerId!, organizerName: names.get(organizerId!)!, contactName: index ? null : "Kavya Rao",
      channel: "instagram_dm", recipient: recipient!, subject: null, text, sendText: index ? text : `${text}\n\n${trackedLink}`,
      link: index ? null : trackedLink, linkNotice: index === 1 ? "too_long" : null, contentHash: String(index).repeat(64), edited: index === 1, purpose: "first_message", createdAt: iso(-2 + index),
      evidence: [{claim: claim!, sources: [{sourceRef: `https://example.com/${organizerId}/events`, observedAt: iso(-3), excerpt: claim!}]}],
      problem: index === 2 ? "The evidence for this message is out of date. Draft it again." : null};
  });
const inHand: SalesInHandOutreach[] = [{draftId: "draft-9", organizerId: "sunday", organizerName: "The Saffron Table", opportunityId: "o9",
  channel: "instagram_dm", instagramHandle: "saffron.table", recipientType: "organizer_account", subject: null, newThread: true,
  text: "Your supper on the 12th sold out in a day.\n\nWould a waitlist help with the next one?", contentHash: "9".repeat(64),
  leasedAt: iso(0), leaseExpiresAt: iso(0.02), leaseExpired: false}];
const messages = {approvals: {approvals, waiting: 3, moreWaiting: false}, approvalsFailed: false, retryApprovals: noop, inHand, onOpen: noop};
const approvalsController = {approvals: {data: messages.approvals, isError: false, refetch: noop}, rows: approvals, next: approvals[1]!, waiting: 3,
  moreWaiting: false, selected: approvals[0]!, position: {index: 1, of: 3, previous: null, next: "draft-1"}, approve: done, reject: done, edit: done,
  isSaving: false} as unknown as SalesApprovalsController;
const outreachController = {status: {isError: false, isPending: false, refetch: noop, data: {waiting: 4, leased: 1, sendable: 3, drafts: {pending: 3, rejected: 1},
  policy: {startingDailyCap: 5, weeklyIncrease: 5, maximumDailyCap: 20, followUpDays: 7, timeZone: "Asia/Kolkata", effectiveFrom: iso(-7), revision: 1},
  quota: {date: "2026-11-01", timeZone: "Asia/Kolkata", cap: 5, used: 1, left: 4}, unconfirmed: {count: 1, items: [{draftId: "draft-8", organizerId: "moonmoth",
    organizerName: "Moonmoth", channel: "instagram_dm", clientId: "example-agent", leasedAt: iso(-2), leaseExpiresAt: iso(-2)}]}}},
items: inHand, held: "1 held: already messaged recently (1)", takeNext: done, report: done, isSaving: false} as unknown as SalesOutreachController;

export const SalesMessagesStory: Story = {
  name: "Messages · to approve",
  beforeEach: pinClock,
  parameters: {catchComponent: {id: "route_sales_messages", states: ["to-approve", "exact-text", "evidence", "review-dock"]}},
  render: () => <SalesMessagesScreen approvals={approvalsController} outreach={outreachController} view="approve" onView={noop}
    selectedDraftId="draft-0" onSelect={noop} />,
};

export const SalesMessagesNoLinkStory: Story = {
  name: "Messages · no tracked link",
  beforeEach: pinClock,
  render: () => <SalesMessagesScreen approvals={{...approvalsController, selected: {...approvals[1]!, linkNotice: null}, next: approvals[2]!,
    position: {index: 2, of: 3, previous: "draft-0", next: "draft-2"}}} outreach={outreachController} view="approve" onView={noop}
    selectedDraftId="draft-1" onSelect={noop} />,
};

export const SalesMessagesSendStory: Story = {
  name: "Messages · to send",
  beforeEach: pinClock,
  parameters: {catchComponent: {id: "workspace_sales_outreach", states: ["in-hand", "unconfirmed", "held"]}},
  render: () => <SalesMessagesScreen approvals={approvalsController} outreach={outreachController} view="send" onView={noop}
    selectedDraftId={null} onSelect={noop} />,
};

const drafts: DraftSummary[] = [
  {draftId: "sent-2", contactId: "c1", opportunityId: "o1", subject: null, status: "pending_review", contentHash: "a".repeat(64), createdAt: iso(-1),
    reviewedAt: null, link: null, linkNotice: null, linkOpens: null},
  {draftId: "sent-1", contactId: "c1", opportunityId: "o1", subject: null, status: "approved", contentHash: "b".repeat(64), createdAt: iso(-9),
    reviewedAt: iso(-8), link: trackedLink, linkNotice: null,
    linkOpens: {person: 2, automatic: 3, unclear: 0, beforeSent: 1, lastPersonAt: iso(-3), capped: false}},
  {draftId: "sent-0", contactId: "c1", opportunityId: "o1", subject: null, status: "approved", contentHash: "c".repeat(64), createdAt: iso(-30),
    reviewedAt: iso(-29), link: trackedLink, linkNotice: null,
    linkOpens: {person: 0, automatic: 2, unclear: 0, beforeSent: 0, lastPersonAt: null, capped: false}},
];
const draftText = "Your last quiz night had a waitlist.\n\nWould a page that keeps one help with the next one?";
const intelligence = {
  catalog: async () => ({policy: null, assessments: [], clauses: [], evaluatedAt: iso(0)}),
  score: async () => ({snapshot: {status: "needs_research", score: null, priority: "unranked", policyVersion: "v1", evaluatedAt: iso(0), factors: []}}),
  account: async () => harbor, contacts: async () => ({rows: [], nextCursor: null}), evidence: async () => ({rows: [], nextCursor: null}),
  drafts: async () => ({rows: drafts}),
  draft: async (draftId: string) => ({draftId, status: "approved", reviewedAt: iso(-8), reviewedBy: "riya", reviewReason: null, sendAuthority: false,
    sendText: `${draftText}\n\n${trackedLink}`, draft: {draftId, contentHash: "b".repeat(64), subject: null, text: draftText, sentences: []}}),
} as unknown as IntelligenceApi;

export const SalesFitAndOutreachStory: Story = {
  name: "Fit and outreach · link opens",
  beforeEach: pinClock,
  render: () => <CatchPaneLayout pattern="reading" main={<QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
    <SalesIntelligenceWorkspace organizerId="harbor" organizerName="Quayside Supper Club" currentUserUid="riya" isAdminOwner={false} api={intelligence} />
  </QueryClientProvider>} />,
  play: async ({canvas, userEvent}) => {
    const [, sent] = await canvas.findAllByRole("button", {name: "Open draft"});
    await userEvent.click(sent!);
    await canvas.findByRole("button", {name: "Copy approved text"});
  },
};

export const SalesTodayStory: Story = {
  name: "Today · a sales associate",
  beforeEach: pinClock,
  parameters: {catchComponent: {id: "route_sales_today", states: ["due-first", "kind-chips", "inspector", "log-dock"]}},
  render: () => (
    <SalesTodayScreen selectedTaskId="t1" onSelect={noop} model={{loadState: "ready", scope: "week", setScope: noop, kind: null, setKind: noop, rows: tasks,
      counts: {due: 3, week: 5, later: 0, kinds: {reply: 1, follow_up: 2, review: 1, pilot: 1}}, selected: tasks[0]!, nextTask: tasks[1]!,
      position: {index: 1, of: 5}, logAndComplete: done, snooze: done, complete: done, isSaving: false, account: harbor, names, messages}} />
  ),
};

const hostsModel = {query: "", setQuery: noop, validSearch: true, researchStatus: null, setResearchStatus: noop, mineOnly: false, setMineOnly: noop, hasNextPage: false, hasPreviousPage: false, nextPage: noop, previousPage: noop,
  isLoading: false, isFailed: false, isSearching: false, retry: noop, offset: 0, hostFailed: false, retryHost: noop, savePerson: async () => true,
  tab: "overview" as const, setTab: noop,
  privateFields: [{fieldId: "sales.who_decides", label: "Who decides", type: "string" as const, recordType: "account" as const, helpText: "the person who says yes", revision: 1}],
  privateFieldsLoading: false, privateFieldsFailed: false, retryPrivateFields: noop, saveCustomValue: async () => true,
  contacts: [{contactId: "c1", displayName: "Kavya Rao", relationship: {revision: 1, role: "Founder", decisionInfluence: "decision_maker" as const,
    primary: true, contactabilityStatus: "unknown" as const, sendAuthority: false as const,
    endpoints: [{kind: "email" as const, value: "kavya@quaysidesupper.example", verificationStatus: "unverified" as const},
      {kind: "instagram" as const, value: "kavya.hosts", verificationStatus: "unverified" as const},
      {kind: "website" as const, value: "https://quaysidesupper.example", verificationStatus: "unverified" as const}]}}],
  logActivity: async () => true, addNextStep: async () => true, completeNextStep: async () => true, saveDeal: async () => true, saveHost: async () => true, addPerson: async () => true,
  evidence: [{evidenceId: "e1", organizerId: "harbor", contactId: null, claimKey: "identity" as const, signalId: null, sourceType: "public_web" as const,
    sourceRef: "instagram.com/quaysidesupper", observedAt: "2026-10-30T09:00:00.000Z", validThrough: null, confidence: "high" as const,
    normalizedValue: "Runs board games and quiz nights in Bandra", excerpt: null}],
  evidenceSignals: [], evidenceLoading: false, evidenceFailed: false, retryEvidence: noop, hasMoreEvidence: false, moreEvidence: noop, addEvidence: async () => true,
  suggestions: [{proposalId: "p1", organizerId: "harbor", revision: 1, status: "pending" as const, createdAt: "2026-10-30T09:00:00.000Z", clientId: "assistant", reviewReason: null,
    evidence: {organizerId: "harbor", claimKey: "recurrence" as const, sourceType: "public_web" as const, sourceRef: "quaysidesupper.example/events",
      observedAt: "2026-10-29T09:00:00.000Z", confidence: "medium" as const, normalizedValue: "About four events a month"}}],
  suggestionsFailed: false, retrySuggestions: noop, hasMoreSuggestions: false, moreSuggestions: noop, reviewSuggestion: async () => true, setHold: async () => true, settleDuplicate: async () => true,
  contactsFailed: false, retryContacts: noop, hasMoreContacts: false, moreContacts: noop, reviewContact: async () => true, importedRoutes: [],
  canEditResearch: true, uid: "sample-owner", isSaving: false, isAdminOwner: true, commercial: null, renderPartnerAccess: null,
  rows: hosts.map(([organizerId, name], index) => ({organizerId, name, city: "Mumbai",
    researchStatus: index < 2 ? "qualified" as const : "needs_research" as const, stage: index < 3 ? "in_conversation" : null,
    nextAction: index === 0 ? "Demo call on Tuesday" : null}))};

export const SalesHostsStory: Story = {
  name: "Hosts",
  beforeEach: pinClock,
  parameters: {catchComponent: {id: "route_sales_hosts", states: ["directory", "host-overview"]}},
  render: () => <SalesHostsScreen model={{...hostsModel, host: null}} onAddHost={noop} onOpenFit={noop} onOpenFitQueue={noop} onOpenPrivacy={noop} onOpenDemo={noop} onOpenOrganizer={noop} onSelect={noop} selectedOrganizerId={null} />,
};

export const SalesHostStory: Story = {
  name: "Hosts · a host page",
  beforeEach: pinClock,
  render: () => <SalesHostsScreen model={{...hostsModel, host: harbor, importedRoutes: [{importRowId: "c".repeat(64), kind: "email",
    value: "hello@quaysidesupper.example", sourceId: "mumbai-outreach", importedAt: "2026-10-28T09:00:00.000Z"}]}} onAddHost={noop} onOpenFit={noop} onOpenFitQueue={noop} onOpenPrivacy={noop} onOpenDemo={noop} onOpenOrganizer={noop} onSelect={noop} selectedOrganizerId="harbor" />,
};

const quoteTerms = {currency: "INR", amountMinor: 500_000, billingCadence: "monthly" as const, scope: "Booking pages and guest messages for one host",
  validUntil: iso(20), sourceFactRefs: ["e1"]};
const dealEvidence = [{evidenceId: "e1", organizerId: "harbor", contactId: null, claimKey: "operation" as const, sourceType: "first_party" as const,
  sourceRef: "Call with Kavya", observedAt: iso(-2), confidence: "high" as const}] as SalesEvidence[];
const commercialModel: SalesHostCommercialModel = {dealId: "o1", selectDeal: noop, recordFailed: false, retryRecord: noop, reportFailed: false, retryReport: noop,
  hasMoreReport: false, moreReport: noop, savePilot: done, reviseQuote: done, approveQuote: done, acceptQuote: done, attestCollection: done, closeWon: done, isSaving: false,
  reportRows: [{opportunityId: "o1", stage: "pilot_running", ownerUid: "sample-owner", pilotStatus: "active", pilotRevision: 2, quoteStatus: "accepted_reviewed", quoteRevision: 3,
    termVersion: 1, paymentStatus: "unknown", manuallyAttestedHostRevenue: null, bookedHostRevenueMinor: null}],
  record: {opportunity: {opportunityId: "o1", organizerId: "harbor", stage: "pilot_running", revision: 4, motion: "first_workflow_pilot", ownerUid: "sample-owner",
    nextStep: "Week two check-in", nextStepAt: iso(3)},
  pilotPlan: {organizerId: "harbor", opportunityId: "o1", revision: 2, status: "active", workflowId: "guest-applications", objective: `Fill two quiz nights through ${brand.name}`,
    successMeasures: ["Forty guests apply", `Host runs check-in on ${brand.name}`], startsAt: iso(-7), endsAt: iso(21),
    reviewEvidence: {evidenceId: "e1", sourceRef: "Call with Kavya", contentHash: "sample", observedAt: iso(-2)}, outcomeEvidence: null},
  quote: {organizerId: "harbor", opportunityId: "o1", quoteId: "q1", revision: 3, termVersion: 1, status: "accepted_reviewed", approvedDecisionId: "d1", acceptedDecisionId: "d2"},
  quoteVersion: {termVersion: 1, terms: quoteTerms, termsHash: "sample"},
  approvedDecision: {decisionId: "d1", evidence: {evidenceId: "e1", sourceRef: "Call with Kavya", contentHash: "sample", observedAt: iso(-2)}},
  acceptedDecision: {decisionId: "d2", evidence: {evidenceId: "e2", sourceRef: "Signed terms from Kavya", contentHash: "sample", observedAt: iso(-1)}},
  settlementAttestation: null, history: [{fromStage: "demo_done", toStage: "pilot_running", reason: null, changedAt: iso(-7)}], historyTruncated: false,
  paymentStatus: "unknown", bookedHostRevenueMinor: null}};

export const SalesHostCommercialStory: Story = {
  name: "Hosts · a deal's pilot, quote and payment",
  beforeEach: pinClock,
  parameters: {adminFrame: "pane", catchComponent: {id: "workspace_sales_host_commercial", states: ["pilot", "quote", "payment-unknown", "stage-history", "every-deal"]}},
  render: () => <SalesHostCommercialWorkspace model={commercialModel} deals={harbor.opportunities} evidence={dealEvidence} hasMoreEvidence={false} moreEvidence={noop} isAdminOwner />,
};

const deals: SalesOpportunity[] = [
  ["harbor", "new_enquiry", "Reply overdue"], ["seaside", "in_conversation", "Follow-up today"], ["northside", "demo_arranged", "Demo Wed"],
  ["sunday", "pilot_running", "Week 2 of 4"], ["moonmoth", "closed_won", "Paying since October"],
].map(([organizerId, stage, nextStep], index) => ({opportunityId: `d${index}`, organizerId: organizerId!, motion: "first_workflow_pilot",
  stage: stage!, ownerUid: "riya", nextStep: nextStep!, nextStepAt: null, revision: 1}));

export const SalesDealsStory: Story = {
  name: "Deals",
  beforeEach: pinClock,
  parameters: {catchComponent: {id: "route_sales_deals", states: ["stage-columns", "team-or-mine"]}},
  render: () => (
    <SalesDealsScreen onOpenHost={noop} model={{scope: "team", setScope: noop, search: "", setSearch: noop, truncated: false,
      counts: {team: 5, mine: 5},
      columns: dealColumns.map((column) => ({...column, cards: deals.filter((deal) => dealColumn(deal) === column.value)
        .map((deal) => ({deal, name: names.get(deal.organizerId) ?? deal.organizerId}))}))}} />
  ),
};

export const MyNominationsStory: Story = {
  name: "My nominations · a stuck one",
  beforeEach: pinClock,
  parameters: {catchComponent: {id: "route_sales_nominations", states: ["filter-chips", "stuck-detail"]}},
  render: () => (
    <MyNominationsScreen onNominate={noop} onSelect={noop} selectedItemId="supply-saffron-table" model={{filter: "all", setFilter: noop,
      rows: sampleNominations, totals: {all: 3, published: 1, waiting: 1, stuck: 1}, hasNextPage: false, hasPreviousPage: false,
      nextPage: noop, previousPage: noop, isLoading: false, error: null, retry: noop, detailError: false, retryDetail: noop,
      detail: {item: {itemId: "supply-saffron-table", type: "stuck", sourceKind: "supplyIntakeRequest", sourceId: "sunday",
        sourcePath: "supplyIntakeRequests/sunday", title: "Saffron Table", subtitle: null, cameFrom: "You on WhatsApp", nominatorUid: "riya",
        city: "mumbai", state: {code: "needs_person", label: "Stuck: Instagram asked to sign in", tone: "danger"}, status: "waiting",
        waitingSince: iso(-0.2), doneAt: null, assigneeUid: null, snoozedUntil: null, recommendation: null, listingEvent: null},
      journey: [{stepId: "submitted", occurredAt: iso(-0.2), title: "You sent a link on WhatsApp", detail: "instagram.com/saffrontable", actorUid: "riya", tone: "ink"},
        {stepId: "failed-1", occurredAt: iso(-0.19), title: "Could not read the page", detail: "Instagram showed a sign-in wall", actorUid: null, tone: "danger"}],
      canWork: false, canDecideClaim: false}}} />
  ),
};
