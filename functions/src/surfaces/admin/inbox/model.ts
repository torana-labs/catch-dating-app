/* eslint-disable max-len */
import {isLiveMarket, marketForIdOrAlias} from "../../../platform/locations/marketConfig";
import {BRAND} from "../../../platform/generated/brand";
import {projectWalkthroughBooking} from "./walkthroughBookings";
import {projectTakedownRequest} from "./takedownRequests";
import {isHostLead} from "./leads";
import {hostResponseDueAt, workingMinutesBetween} from "./replyTime";
import {searchTokens} from "./search";

/**
 * The Admin inbox: one list of everything waiting on a person. Each source
 * document (a Supply Intake request, an organizer claim, a website or partner
 * enquiry, a launch access application, an imported event) projects to one
 * item, and every step it took projects to a journey step. These functions
 * are pure: the store reads and writes, the triggers call the store.
 */

export const INBOX_ITEMS_COLLECTION = "adminInboxItems";
export const INBOX_JOURNEY_COLLECTION = "adminInboxJourney";

export const INBOX_ITEM_TYPES = ["listing", "event", "claim", "enquiry", "lead", "access", "stuck", "takedown"] as const;
export type InboxItemType = typeof INBOX_ITEM_TYPES[number];

export const INBOX_SOURCE_KINDS = ["supplyIntakeRequest", "organizerClaimRequest", "salesInboundIntent", "accessApplication", "externalEvent", "walkthroughBooking", "takedownRequest"] as const;
export type InboxSourceKind = typeof INBOX_SOURCE_KINDS[number];

/** working: nobody needs to act yet. waiting/snoozed: a person does. done: decided or gone. */
export type InboxStatus = "working" | "waiting" | "snoozed" | "done";
export type InboxTone = "neutral" | "info" | "success" | "warning" | "danger";
export type JourneyTone = "ink" | "success" | "warning" | "danger" | "muted";

export interface InboxState {
  code: string;
  label: string;
  tone: InboxTone;
}

export interface InboxRecommendation {
  decision: "approve" | "reject";
  byUid: string;
  at: string;
  note: string;
}

/** A person's decision to close an item whose source would keep it open. */
export interface InboxDismissal {
  byUid: string;
  at: string;
  note: string;
  stateBefore: InboxState;
}

/** The first time staff answered someone who wrote to us. */
export interface InboxFirstReply {
  byUid: string;
  at: string;
  /** Working time from when they wrote, by the reply deadline's clock. */
  workingMinutes: number;
  stateBefore: InboxState;
}

/** Where a listing's imported event is reviewed and published from. */
export interface InboxListingEventRef {
  intakeRequestId: string;
  eventWorkItemId: string;
}

export interface InboxItemDocument {
  schemaVersion: 1;
  itemId: string;
  type: InboxItemType;
  sourceKind: InboxSourceKind;
  sourceId: string;
  sourcePath: string;
  title: string;
  subtitle: string | null;
  cameFrom: string;
  nominatorUid: string | null;
  city: string | null;
  state: InboxState;
  status: InboxStatus;
  waitingSince: string;
  updatedAt: string;
  doneAt: string | null;
  assigneeUid: string | null;
  snoozedUntil: string | null;
  recommendation: InboxRecommendation | null;
  listingEvent?: InboxListingEventRef | null;
  dismissal?: InboxDismissal | null;
  /** A host lead or walkthrough, which Sales may see. */
  salesLead?: boolean;
  /** When someone still waiting for a first reply should have had it. */
  replyDueAt?: string | null;
  firstReply?: InboxFirstReply | null;
  /** The day staff said they'd come back to a lead; it shows in Sales Today. */
  followUpAt?: string | null;
  searchTokens?: string[];
}

export interface JourneyStep {
  stepId: string;
  occurredAt: string;
  title: string;
  detail: string | null;
  actorUid: string | null;
  tone: JourneyTone;
}

export interface InboxJourneyStepDocument extends JourneyStep {
  schemaVersion: 1;
  itemId: string;
}

export type InboxLifecycle = "working" | "open" | "closed";

/** What a source document says about its item; the store adds who holds it. */
export interface InboxProjection {
  itemId: string;
  type: InboxItemType;
  sourceKind: InboxSourceKind;
  sourceId: string;
  sourcePath: string;
  title: string;
  subtitle: string | null;
  cameFrom: string;
  nominatorUid: string | null;
  city: string | null;
  state: InboxState;
  lifecycle: InboxLifecycle;
  waitingSince: string;
  closedAt: string | null;
  recommendation: InboxRecommendation | null;
  listingEvent?: InboxListingEventRef | null;
  /** Set for a website enquiry; a walkthrough booking always is one. */
  salesLead?: boolean;
  journey: JourneyStep[];
}

/** Names and places a projection needs from other documents. */
export interface InboxContext {
  organizerName?: string | null;
  organizerCity?: string | null;
  personName?: string | null;
}

export const sourceCollections: Record<InboxSourceKind, string> = {
  supplyIntakeRequest: "supplyIntakeRequests",
  organizerClaimRequest: "organizerClaimRequests",
  salesInboundIntent: "salesInboundIntents",
  accessApplication: "accessApplications",
  externalEvent: "externalEvents",
  walkthroughBooking: "walkthroughBookings",
  takedownRequest: "takedownRequests",
};

const itemPrefixes: Record<InboxSourceKind, string> = {
  supplyIntakeRequest: "supply",
  organizerClaimRequest: "claim",
  salesInboundIntent: "enquiry",
  accessApplication: "access",
  externalEvent: "event",
  walkthroughBooking: "walkthrough",
  takedownRequest: "takedown",
};

export function inboxItemId(kind: InboxSourceKind, sourceId: string): string {
  return `${itemPrefixes[kind]}-${sourceId}`;
}

export function journeyStepDocId(itemId: string, stepId: string): string {
  return `${itemId}~${stepId}`;
}

type Data = Record<string, unknown>;

/**
 * Projects one source document. Null when the document never belongs in the
 * inbox (an event refresh, an unreadable document).
 */
export function projectInboxSource(kind: InboxSourceKind, sourceId: string, data: Data,
  context: InboxContext = {}): InboxProjection | null {
  switch (kind) {
  case "supplyIntakeRequest": return projectSupplyIntakeRequest(sourceId, data);
  case "organizerClaimRequest": return projectClaim(sourceId, data, context);
  case "salesInboundIntent": return projectEnquiry(sourceId, data);
  case "accessApplication": return projectAccess(sourceId, data, context);
  case "externalEvent": return projectExternalEvent(sourceId, data, context);
  case "walkthroughBooking": return projectWalkthroughBooking(sourceId, data);
  case "takedownRequest": return projectTakedownRequest(sourceId, data);
  }
}

const submitterLabels: Record<string, string> = {
  associate: "Sales associate", partner: "Partner", organizer: "The organizer", system: "Discovery",
};

function projectSupplyIntakeRequest(sourceId: string, data: Data): InboxProjection | null {
  const request = record(data.request);
  // An event refresh, and a link a visitor imports into their own try-it
  // workspace, are never staff's to review.
  if (!request || request.kind === "event_refresh" || record(request.origin)?.kind === "try_it_import") return null;
  const seed = record(request.seed);
  const submittedBy = record(request.submittedBy);
  const origin = record(request.origin);
  const result = record(data.result);
  const failure = record(data.failure);
  const approval = record(data.approval);
  const urls = strings(seed?.urls);
  const submittedAt = iso(request.submittedAt) ?? iso(data.createdAt) ?? epoch;
  const updatedAt = iso(data.updatedAt) ?? submittedAt;
  const who = submitterLabels[String(submittedBy?.role)] ?? "Someone";
  const channel = String(origin?.kind ?? "");
  const cameFrom = channel === "message_nomination" ? `${who} on WhatsApp` :
    channel === "admin_nomination" ? `${who} in Admin` :
      channel === "sales_inbound_intent" ? "Host website" :
        channel === "discovery_run" ? "Discovery" : who;
  const market = marketForIdOrAlias(text(request.market));
  const city = market?.slug ?? text(request.market);
  const journey: JourneyStep[] = [{
    stepId: "submitted",
    occurredAt: submittedAt,
    title: channel === "message_nomination" ? `${who} sent a link on WhatsApp` :
      channel === "sales_inbound_intent" ? "Came in from the host website" :
        channel === "discovery_run" ? "Found by discovery" :
          request.kind === "self_submission" ? "The organizer sent their own details" : `${who} nominated it`,
    detail: urls[0] ?? text(seed?.name),
    actorUid: text(submittedBy?.uid),
    tone: "ink",
  }];
  const receipts = Array.isArray(result?.captureReceipts) ? result.captureReceipts.map(record) : [];
  receipts.forEach((receipt, index) => {
    if (!receipt) return;
    const url = text(receipt.finalUrl) ?? text(receipt.requestedUrl);
    const read = receipt.outcome === "fetched";
    journey.push({
      stepId: `page-${index + 1}`,
      occurredAt: iso(receipt.capturedAt) ?? updatedAt,
      title: read ? `Read ${hostOf(url) ?? "a page"}` : `Could not read ${hostOf(url) ?? "a page"}`,
      detail: read ? url : humanize(text(receipt.outcome)),
      actorUid: null,
      tone: read ? "ink" : "danger",
    });
  });
  const gaps = strings(result?.gaps);
  if (data.status === "completed" && result) {
    const events = nonNegative(result.eventCount);
    journey.push({
      stepId: "listing-built",
      occurredAt: updatedAt,
      title: "Built a listing",
      detail: [`${events} upcoming ${events === 1 ? "event" : "events"}`, gaps.length ? `${gaps.length} to check` : null]
        .filter(Boolean).join(" · "),
      actorUid: null,
      tone: "ink",
    });
  }
  if (failure) {
    journey.push({
      stepId: `failed-${nonNegative(failure.attempts) || 1}`,
      occurredAt: iso(failure.at) ?? updatedAt,
      title: "Could not finish",
      detail: text(failure.message),
      actorUid: null,
      tone: "danger",
    });
  }
  if (approval) {
    const approvedAt = iso(approval.approvedAt) ?? updatedAt;
    journey.push({stepId: "approved", occurredAt: approvedAt, title: "Approved", detail: null,
      actorUid: text(approval.approvedByUid), tone: "success"});
    journey.push({stepId: "published", occurredAt: approvedAt, title: "Published unclaimed, hidden from search",
      detail: "The organizer can claim it", actorUid: null, tone: "success"});
  }

  let type: InboxItemType = "listing";
  let lifecycle: InboxLifecycle;
  let state: InboxState;
  let closedAt: string | null = null;
  if (data.status === "failed") {
    type = "stuck";
    lifecycle = "open";
    state = {code: "needs_person", label: "Needs a person", tone: "danger"};
  } else if (data.status === "completed" && approval) {
    lifecycle = "closed";
    closedAt = iso(approval.approvedAt) ?? updatedAt;
    state = {code: "approved", label: "Approved and published", tone: "success"};
  } else if (data.status === "completed") {
    lifecycle = "open";
    state = market && !isLiveMarket(market) ?
      {code: "outside_launch_cities", label: "Outside launch cities", tone: "warning"} :
      result?.researchNeeded === true ? {code: "needs_research", label: "Needs research", tone: "warning"} :
        gaps.length ? {code: "gaps", label: `${gaps.length} ${gaps.length === 1 ? "check" : "checks"} left`, tone: "warning"} :
          {code: "ready", label: "Ready to decide", tone: "success"};
  } else {
    lifecycle = "working";
    state = data.status === "running" ?
      {code: "reading", label: "Reading pages", tone: "neutral"} :
      {code: "queued", label: "Queued", tone: "neutral"};
  }
  return {
    itemId: inboxItemId("supplyIntakeRequest", sourceId),
    type,
    sourceKind: "supplyIntakeRequest",
    sourceId,
    sourcePath: `${sourceCollections.supplyIntakeRequest}/${sourceId}`,
    title: text(seed?.name) ?? pageOf(urls[0] ?? null) ?? "Unnamed organizer",
    subtitle: type === "stuck" ? text(failure?.message) : urls[0] ?? null,
    cameFrom,
    nominatorUid: text(submittedBy?.uid),
    city,
    state,
    lifecycle,
    waitingSince: submittedAt,
    closedAt,
    recommendation: null,
    journey,
  };
}

const requesterRoles: Record<string, string> = {
  owner: "owner", founder: "founder", manager: "manager", marketer: "marketer", venueManager: "venue manager", other: "team member",
};

function projectClaim(sourceId: string, data: Data, context: InboxContext): InboxProjection | null {
  const organizerId = text(data.organizerId);
  if (!organizerId) return null;
  const createdAt = iso(data.createdAt) ?? epoch;
  const requester = text(data.requesterName) ?? "Someone";
  const role = requesterRoles[String(data.requesterRole)] ?? "team member";
  const proofs = strings(data.proofUrls).length;
  const recommendation = recommendationOf(data.recommendation);
  const organizerName = context.organizerName ?? "Organizer page";
  const journey: JourneyStep[] = [{
    stepId: "asked", occurredAt: createdAt, title: `Asked to claim ${organizerName}`,
    detail: `${requester}, ${role} · ${proofs} proof ${proofs === 1 ? "link" : "links"}`,
    actorUid: text(data.requesterUid), tone: "ink",
  }];
  if (recommendation) {
    journey.push({stepId: "recommended", occurredAt: recommendation.at,
      title: recommendation.decision === "approve" ? "Recommended approval" : "Recommended rejection",
      detail: recommendation.note, actorUid: recommendation.byUid, tone: "ink"});
  }
  const status = String(data.status);
  const decidedAt = iso(data.decidedAt);
  if (status === "approved" || status === "rejected") {
    journey.push({stepId: "decided", occurredAt: decidedAt ?? iso(data.updatedAt) ?? createdAt,
      title: status === "approved" ? `${requester} runs the page` : "Claim rejected",
      detail: text(data.decisionReason), actorUid: text(data.decidedByUid),
      tone: status === "approved" ? "success" : "warning"});
  } else if (status === "withdrawn" || status === "superseded") {
    journey.push({stepId: "closed", occurredAt: iso(data.updatedAt) ?? createdAt,
      title: status === "withdrawn" ? "Withdrawn by the requester" : "Another claim was verified first",
      detail: null, actorUid: null, tone: "muted"});
  }
  const open = status === "pending";
  const closedLabels: Record<string, InboxState> = {
    approved: {code: "approved", label: "Approved", tone: "success"},
    rejected: {code: "rejected", label: "Rejected", tone: "neutral"},
    withdrawn: {code: "withdrawn", label: "Withdrawn", tone: "neutral"},
    superseded: {code: "superseded", label: "Superseded", tone: "neutral"},
  };
  const state: InboxState = !open ? closedLabels[status] ?? {code: status, label: humanize(status) ?? status, tone: "neutral"} :
    recommendation ? {code: "recommended",
      label: recommendation.decision === "approve" ? "Recommended: approve" : "Recommended: reject",
      tone: recommendation.decision === "approve" ? "success" : "warning"} :
      proofs ? {code: "proof", label: `${proofs} proof ${proofs === 1 ? "link" : "links"}`, tone: "warning"} :
        {code: "no_proof", label: "No proof yet", tone: "danger"};
  return {
    itemId: inboxItemId("organizerClaimRequest", sourceId),
    type: "claim",
    sourceKind: "organizerClaimRequest",
    sourceId,
    sourcePath: `${sourceCollections.organizerClaimRequest}/${sourceId}`,
    title: organizerName,
    subtitle: `Claim by ${requester}, ${role}`,
    cameFrom: "Host app",
    nominatorUid: null,
    city: cityOf(context.organizerCity),
    state,
    lifecycle: open ? "open" : "closed",
    waitingSince: createdAt,
    closedAt: open ? null : decidedAt ?? iso(data.updatedAt) ?? createdAt,
    recommendation,
    journey,
  };
}

const startedState: InboxState = {code: "started", label: "Started, not finished", tone: "warning"};

function projectEnquiry(sourceId: string, data: Data): InboxProjection | null {
  if (typeof data.leadKind === "string") return projectLead(sourceId, data);
  const createdAt = iso(data.createdAt) ?? epoch;
  const partner = data.source === "partner";
  // A Facebook or Instagram lead form; its host application may name the club.
  const metaAd = data.source === "meta_lead_ad";
  // Optional; older intents carry no programme and read as an events Host.
  const weddings = data.programme === "weddings";
  // Saved at step one: "started" until the same person sends the rest.
  const started = weddings && record(data.programmeApplication)?.stage === "started";
  const finishedAt = weddings ? iso(data.programmeFinishedAt) : null;
  const status = String(data.status);
  const journey: JourneyStep[] = [{
    stepId: "received", occurredAt: createdAt,
    title: partner ? "A partner nominated an organizer" :
      metaAd ? "Lead from a Facebook or Instagram ad" :
        started || finishedAt ? "Weddings pilot application started on the website" :
          weddings ? "Weddings pilot application from the website" :
            "Enquiry from the host website",
    detail: text(data.fullName), actorUid: text(data.partnerUid), tone: "ink",
  }];
  if (finishedAt) {
    journey.push({stepId: "finished", occurredAt: finishedAt, title: "Finished the application",
      detail: null, actorUid: null, tone: "success"});
  }
  if (status === "linked") {
    journey.push({stepId: "linked", occurredAt: iso(data.linkedAt) ?? iso(data.updatedAt) ?? createdAt,
      title: "Linked to an organizer", detail: text(data.organizerId), actorUid: text(data.linkedBy), tone: "success"});
  } else if (status === "dismissed") {
    journey.push({stepId: "dismissed", occurredAt: iso(data.updatedAt) ?? createdAt, title: "Dismissed",
      detail: null, actorUid: null, tone: "muted"});
  }
  journey.push(...whatsappTemplateSteps(data));
  const open = status === "needs_identity_review";
  return {
    itemId: inboxItemId("salesInboundIntent", sourceId),
    type: "enquiry",
    sourceKind: "salesInboundIntent",
    sourceId,
    sourcePath: `${sourceCollections.salesInboundIntent}/${sourceId}`,
    title: text(data.fullName) ?? "Host enquiry",
    subtitle: partner ? "Partner nomination" :
      weddings ? weddingsSubtitle(data) : metaAd ? metaLeadSubtitle(data) :
        `Wants to run events on ${BRAND.name}`,
    cameFrom: partner ? "Partner" : metaAd ? "Meta lead ad" :
      weddings ? "Weddings website" : "Host website",
    nominatorUid: text(data.partnerUid),
    city: cityOf(text(data.city)),
    state: open ? started ? startedState : {code: "new", label: "New", tone: "neutral"} :
      status === "linked" ? {code: "linked", label: "Linked to a host", tone: "success"} :
        {code: "dismissed", label: "Dismissed", tone: "neutral"},
    lifecycle: open ? "open" : "closed",
    waitingSince: createdAt,
    closedAt: open ? null : iso(data.linkedAt) ?? iso(data.updatedAt) ?? createdAt,
    recommendation: null,
    salesLead: isHostLead(data),
    journey,
  };
}

const leadLabels: Record<string, string> = {
  guide: "Send the setup guide", walkthrough: "Walkthrough request", demo: "Demo request", venue: "List a space",
  story: "Put forward for a story", referral: "Host referral", org_contact: "College, team or brand",
  city_alerts: "New plans in their city", app_link: "App link request",
};

const appLinkApps: Record<string, string> = {host: BRAND.stores.hostAppName};

const interestLabels: Record<string, string> = {
  runs: "Runs", courts: "Courts", dinners: "Dinners", quizzes: "Quizzes", nights_out: "Nights out", fitness: "Fitness",
  workshops: "Workshops", books: "Book clubs",
};

/** What a lead asked for, in a line: "60 standing · Tuesdays", "Lantern Lane Social · @lanternlane". */
function leadDetail(kind: string, lead: Data): string | null {
  const payload = record(lead[{org_contact: "orgContact", city_alerts: "cityAlerts", app_link: "appLink"}[kind] ?? kind]) ?? {};
  const parts = (...values: unknown[]) => values.map(text).filter(Boolean).join(" · ") || null;
  switch (kind) {
  case "guide": return text(payload.format) ? `${humanize(text(payload.format))} guide` : null;
  case "walkthrough": return parts(payload.preferredTime, payload.organisation, payload.whatYouRun);
  case "demo": return parts(payload.whatYouHost, payload.currentQuestions);
  case "venue": return parts(payload.area, payload.capacity, payload.nights);
  case "story": return parts(payload.communityName, payload.cadence);
  case "referral": {
    const credit = record(lead.referralCredit);
    return parts(payload.hostName, payload.hostLink, payload.relationship,
      credit?.status === "referrer_account" ? "Referrer signed in" : "Referrer not signed in, no credit");
  }
  case "org_contact": return parts(humanize(text(payload.orgType)), payload.orgName, payload.message);
  case "city_alerts": return strings(payload.interests).map((interest) => interestLabels[interest] ?? interest).join(", ") ||
    "Any plans";
  case "app_link": {
    const app = text(payload.app);
    return `Asked for the ${app ? appLinkApps[app] ?? humanize(app) : "app"} link on WhatsApp`;
  }
  default: return null;
  }
}

/**
 * A website lead (joinWaitlist requestKind): a person waiting for a WhatsApp
 * reply. Apart from the automatic Host app link or welcome, nothing is sent for staff,
 * so it waits until someone replies (or sends the follow-up template) and
 * closes it with what they said. A referral closes itself when its listing
 * is approved and links it.
 */
function projectLead(sourceId: string, data: Data): InboxProjection {
  const kind = String(data.leadKind);
  const lead = record(data.lead) ?? {};
  const label = leadLabels[kind] ?? "Website lead";
  const createdAt = iso(data.createdAt) ?? epoch;
  const status = String(data.status);
  const venue = kind === "venue" ? text(record(lead.venue)?.spaceName) : null;
  const named = venue ?? text(data.fullName);
  const phone = text(data.phone);
  const journey: JourneyStep[] = [{stepId: "received", occurredAt: createdAt, title: `${label} from the website`,
    detail: text(lead.sourcePage), actorUid: null, tone: "ink"}];
  if (status === "linked") {
    journey.push({stepId: "linked", occurredAt: iso(data.linkedAt) ?? iso(data.updatedAt) ?? createdAt,
      title: "Linked to an organizer", detail: text(data.organizerId), actorUid: text(data.linkedBy), tone: "success"});
  } else if (status === "dismissed") {
    journey.push({stepId: "dismissed", occurredAt: iso(data.updatedAt) ?? createdAt, title: "Dismissed",
      detail: null, actorUid: null, tone: "muted"});
  }
  journey.push(...whatsappTemplateSteps(data));
  const open = status === "needs_identity_review";
  return {
    itemId: inboxItemId("salesInboundIntent", sourceId),
    type: "lead",
    sourceKind: "salesInboundIntent",
    sourceId,
    sourcePath: `${sourceCollections.salesInboundIntent}/${sourceId}`,
    title: named ? `${label}: ${named}` : label,
    subtitle: [phone ? `WhatsApp ${phone}` : null, leadDetail(kind, lead)].filter(Boolean).join(" · ") || null,
    cameFrom: text(lead.sourcePage) ? `Website ${text(lead.sourcePage)}` : "Website",
    nominatorUid: null,
    city: cityOf(text(data.city)),
    state: open ? {code: "reply_on_whatsapp", label: "Reply on WhatsApp", tone: "warning"} :
      status === "linked" ? {code: "linked", label: "Linked to a host", tone: "success"} :
        {code: "dismissed", label: "Dismissed", tone: "neutral"},
    lifecycle: open ? "open" : "closed",
    waitingSince: createdAt,
    closedAt: open ? null : iso(data.linkedAt) ?? iso(data.updatedAt) ?? createdAt,
    recommendation: null,
    salesLead: isHostLead(data),
    journey,
  };
}

const templateLabels: Record<string, string> = {
  host_app_link: `the ${BRAND.stores.hostAppName} app link`,
  host_lead_welcome: "the welcome",
};

/**
 * What Catch's WhatsApp number sent the lead by itself: the automatic Host
 * app link or welcome. One step per settled outcome; a send still in flight
 * shows once it settles. Follow-ups staff send are in the person's Support
 * thread.
 */
function whatsappTemplateSteps(data: Data): JourneyStep[] {
  return (["appLinkWhatsapp", "welcomeWhatsapp"] as const).flatMap((field) => {
    const send = record(data[field]);
    const state = text(send?.state);
    const occurredAt = iso(send?.attemptedAt);
    if (!send || !state || state === "sending" || !occurredAt) return [];
    const what = templateLabels[String(send.templateName)] ?? "a template message";
    const code = typeof send.deliveryErrorCode === "number" ? `WhatsApp error ${send.deliveryErrorCode}` : null;
    const [title, detail, tone]: [string, string | null, JourneyTone] =
      state === "accepted" ? [`Sent ${what} on WhatsApp`, `From ${BRAND.name}'s number; replies land in Support`, "success"] :
        state === "failed" ? [`WhatsApp refused ${what}`, code ?? "Not sent; reply by hand", "danger"] :
          state === "unknown" ? [`Couldn't confirm ${what} was sent`, "Check their Support thread before sending anything", "warning"] :
            [`Didn't send ${what}`, send.skipReason === "stopped" ? `They sent STOP to ${BRAND.name}'s number` :
              send.skipReason === "recentlySent" ? "Their number had a welcome in the last week" :
                "No WhatsApp sender is set up here", "muted"];
    return [{stepId: `whatsapp-${text(send.messageId) ?? field}-${state}`, occurredAt, title, detail,
      actorUid: text(send.actorUid), tone}];
  });
}

/** "Meher Shah Weddings · 12 Dec wedding" from the programme answers. */
function metaLeadSubtitle(data: Data): string {
  const application = data.hostApplication &&
    typeof data.hostApplication === "object" ?
    data.hostApplication as Data : {};
  const organization = text(application.organizationName);
  return organization ? `${organization}, wants to run events on ${BRAND.name}` :
    `Wants to run events on ${BRAND.name}`;
}

function weddingsSubtitle(data: Data): string {
  const application = data.programmeApplication &&
    typeof data.programmeApplication === "object" ?
    data.programmeApplication as Data : {};
  const parts = [text(application.planningCompany),
    text(application.weddingDate) ? `wedding from ${
      text(application.weddingDate)}` : null].filter(Boolean);
  const label = application.stage === "started" ? "Weddings pilot, form not finished" : "Weddings pilot";
  return parts.length ? `${label}: ${parts.join(", ")}` :
    `Wants to run a wedding on ${BRAND.name}`;
}

const accessStates: Record<string, InboxState> = {
  waitlisted: {code: "waitlisted", label: "Waitlisted", tone: "neutral"},
  invited: {code: "invited", label: "Invited", tone: "success"},
  approvedForProfile: {code: "approved", label: "Approved", tone: "success"},
  activeMember: {code: "active", label: "Active member", tone: "success"},
  paused: {code: "paused", label: "Paused", tone: "neutral"},
  notSelectedYet: {code: "not_selected", label: "Not selected yet", tone: "neutral"},
};

function projectAccess(sourceId: string, data: Data, context: InboxContext): InboxProjection | null {
  const submittedAt = iso(data.submittedAt) ?? iso(data.createdAt) ?? epoch;
  const status = String(data.status);
  const open = status === "pending";
  const submissions = nonNegative(data.submissionCount) || 1;
  const journey: JourneyStep[] = [{
    stepId: `submitted-${submissions}`, occurredAt: submittedAt,
    title: submissions > 1 ? "Asked for launch access again" : "Asked for launch access",
    detail: text(data.whyCatch), actorUid: sourceId, tone: "ink",
  }];
  const reviewedAt = iso(data.reviewedAt);
  if (!open && reviewedAt) {
    journey.push({stepId: `reviewed-${submissions}`, occurredAt: reviewedAt,
      title: `Decision: ${(accessStates[status]?.label ?? humanize(status) ?? status).toLowerCase()}`,
      detail: text(data.reviewNote), actorUid: text(data.reviewerUid), tone: "success"});
  }
  const wants = data.role === "host" ? "Wants to host" : data.role === "both" ? "Wants to join and host" : "Wants to join";
  return {
    itemId: inboxItemId("accessApplication", sourceId),
    type: "access",
    sourceKind: "accessApplication",
    sourceId,
    sourcePath: `${sourceCollections.accessApplication}/${sourceId}`,
    title: context.personName ?? "Launch access request",
    subtitle: wants,
    cameFrom: text(data.inviteCode) ? "Invite code" : text(data.referralSource) ? `Heard from ${text(data.referralSource)}` : "App sign-up",
    nominatorUid: null,
    city: cityOf(text(data.city)),
    state: open ? {code: "new", label: "New", tone: "neutral"} :
      accessStates[status] ?? {code: status, label: humanize(status) ?? status, tone: "neutral"},
    lifecycle: open ? "open" : "closed",
    waitingSince: submittedAt,
    closedAt: open ? null : reviewedAt ?? iso(data.updatedAt) ?? submittedAt,
    recommendation: null,
    journey,
  };
}

const platformLabels: Record<string, string> = {
  bookMyShow: "BookMyShow", district: "District", luma: "Luma", partiful: "Partiful", sortMyScene: "SortMyScene",
};

function projectExternalEvent(sourceId: string, data: Data, context: InboxContext): InboxProjection | null {
  const external = record(data.externalSource);
  const discovery = record(data.discovery);
  const review = record(data.review);
  const createdAt = iso(data.createdAt) ?? epoch;
  const platform = platformLabels[String(external?.platform)] ?? "an event site";
  const publication = String(data.publicationStatus);
  const open = publication === "draft" && data.status === "active";
  const decidedAt = iso(review?.decidedAt);
  const journey: JourneyStep[] = [{
    stepId: "found", occurredAt: createdAt, title: `Found on ${platform}`,
    detail: text(external?.eventUrl) ?? text(external?.sourceUrl), actorUid: null, tone: "ink",
  }];
  if (!open) {
    journey.push({stepId: `closed-${publication}`, occurredAt: decidedAt ?? iso(data.updatedAt) ?? createdAt,
      title: publication === "public" ? "Published" : data.status === "cancelled" ? "Cancelled" : publication === "removed" ? "Taken down" : "Archived",
      detail: text(review?.note), actorUid: null, tone: publication === "public" ? "success" : "muted"});
  }
  const startsAt = iso(data.startTime);
  return {
    itemId: inboxItemId("externalEvent", sourceId),
    type: "event",
    sourceKind: "externalEvent",
    sourceId,
    sourcePath: `${sourceCollections.externalEvent}/${sourceId}`,
    title: text(data.title) ?? "Imported event",
    subtitle: [context.organizerName ?? null, startsAt ? eventDateLabel(startsAt) : null].filter(Boolean).join(" · ") || null,
    cameFrom: platform === "an event site" ? "Event import" : platform,
    nominatorUid: null,
    city: cityOf(text(discovery?.citySlug)),
    state: open ? (discovery?.manualApprovalRequired === true ?
      {code: "needs_review", label: "Needs a review", tone: "warning"} :
      {code: "ready", label: "Ready to publish", tone: "success"}) :
      publication === "public" ? {code: "published", label: "Published", tone: "success"} :
        {code: publication, label: humanize(publication) ?? publication, tone: "neutral"},
    lifecycle: open ? "open" : "closed",
    waitingSince: createdAt,
    closedAt: open ? null : decidedAt ?? iso(data.updatedAt) ?? createdAt,
    recommendation: null,
    journey,
  };
}

/** One event of an approved listing that has not published, as the import plan sees it now. */
export interface ListingEventFacts {
  intakeRequestId: string;
  approvedAt: string;
  organizerName: string | null;
  citySlug: string | null;
  eventWorkItemId: string;
  eventId: string;
  title: string | null;
  startAt: string;
  platform: string;
  sourceUrl: string;
  planState: "ready" | "needs_resolution" | "blocked";
  blockers: string[];
  findings: Array<{check: string; field: string; match: string}>;
}

const endedBlockers = ["event_already_ended", "event_cancelled"];

function listingEventState(facts: ListingEventFacts): InboxState {
  if (facts.planState === "blocked") {
    return facts.blockers.some((code) => endedBlockers.includes(code)) ?
      {code: "ended", label: "Already over", tone: "neutral"} :
      {code: "blocked", label: "Cannot publish", tone: "danger"};
  }
  const checks = facts.findings.length + facts.blockers.length;
  return checks > 0 ?
    {code: "needs_review", label: `${checks} ${checks === 1 ? "check" : "checks"} left`, tone: "warning"} :
    {code: "ready", label: "Ready to publish", tone: "success"};
}

function findingLabel(finding: ListingEventFacts["findings"][number]): string {
  return finding.check === "dating_framing" ? `Its ${finding.field} says "${finding.match}"` :
    finding.check === "price_missing" ? "Its page states no price" : `It names another organizer (${finding.match})`;
}

/**
 * An imported event has no external event document until it publishes, so a
 * waiting one projects from its listing. It shares the item its document would
 * write, so publishing closes this same item, journey and all.
 */
export function projectListingEvent(facts: ListingEventFacts): InboxProjection {
  const platform = platformLabels[facts.platform] ?? "an event site";
  const state = listingEventState(facts);
  const reasons = [...facts.findings.map(findingLabel), ...facts.blockers.map((code) => humanize(code) ?? code)];
  const startsAt = iso(facts.startAt);
  const closed = state.code === "ended";
  return {
    itemId: inboxItemId("externalEvent", facts.eventId),
    type: "event",
    sourceKind: "externalEvent",
    sourceId: facts.eventId,
    sourcePath: `${sourceCollections.externalEvent}/${facts.eventId}`,
    title: facts.title?.trim() || "Imported event",
    subtitle: [facts.organizerName, startsAt ? eventDateLabel(startsAt) : null].filter(Boolean).join(" · ") || null,
    cameFrom: platform === "an event site" ? "Event import" : platform,
    nominatorUid: null,
    city: cityOf(facts.citySlug),
    state,
    lifecycle: closed ? "closed" : "open",
    waitingSince: facts.approvedAt,
    closedAt: closed ? startsAt : null,
    recommendation: null,
    listingEvent: {intakeRequestId: facts.intakeRequestId, eventWorkItemId: facts.eventWorkItemId},
    journey: [
      {stepId: "found", occurredAt: facts.approvedAt, title: `Found on ${platform}`, detail: facts.sourceUrl,
        actorUid: null, tone: "ink"},
      ...reasons.length && !closed ? [{stepId: "left-for-a-person", occurredAt: facts.approvedAt,
        title: "Left for a person", detail: reasons.join("; "), actorUid: null,
        tone: "warning" as const}] : [],
    ],
  };
}

const dismissedState: InboxState = {code: "dismissed", label: "Dismissed", tone: "neutral"};
const repliedState: InboxState = {code: "replied", label: "Replied", tone: "neutral"};

/** Someone who wrote to us from the website or an ad, and waits for a person to answer. */
export function awaitsReply(item: Pick<InboxItemDocument, "sourceKind" | "status">): boolean {
  return item.sourceKind === "salesInboundIntent" && (item.status === "waiting" || item.status === "snoozed");
}

/** When the first reply is due, or null once answered, closed or never owed. */
export function replyDueAt(item: Pick<InboxItemDocument, "sourceKind" | "status" | "waitingSince" | "firstReply">): string | null {
  if (!awaitsReply(item) || item.firstReply) return null;
  const due = hostResponseDueAt(Date.parse(item.waitingSince));
  return due === null ? null : new Date(due).toISOString();
}

/** The fields worked out from the rest of the item, so every write keeps them in step. */
function derived(item: InboxItemDocument): InboxItemDocument {
  const done = item.status === "done";
  return {...item, replyDueAt: replyDueAt(item), followUpAt: done ? null : item.followUpAt ?? null,
    searchTokens: item.state.code === "removed" ? [] : searchTokens([item.title, item.subtitle, item.cameFrom])};
}

/**
 * The item a projection becomes, keeping who holds it. A snooze holds until it
 * ends; a decided item keeps the moment it was first done. A dismissal holds
 * while the source stays open, so the next source write does not bring it back,
 * except a weddings application dismissed half-filled and then finished.
 */
export function nextInboxItem(projection: InboxProjection, existing: InboxItemDocument | null,
  now: Date): InboxItemDocument {
  const nowIso = now.toISOString();
  const snoozed = existing?.status === "snoozed" && existing.snoozedUntil !== null &&
    existing.snoozedUntil > nowIso;
  const finishedSince = existing?.dismissal?.stateBefore.code === startedState.code &&
    projection.state.code !== startedState.code;
  const dismissal = projection.lifecycle === "open" && existing?.dismissal && !finishedSince ?
    {...existing.dismissal, stateBefore: projection.state} : null;
  const status: InboxStatus = dismissal || projection.lifecycle === "closed" ? "done" :
    projection.lifecycle === "working" ? "working" : snoozed ? "snoozed" : "waiting";
  const firstReply = existing?.firstReply ? {...existing.firstReply, stateBefore: projection.state} : null;
  const replied = firstReply && projection.lifecycle === "open" && projection.sourceKind === "salesInboundIntent";
  return derived({
    schemaVersion: 1,
    itemId: projection.itemId,
    type: projection.type,
    sourceKind: projection.sourceKind,
    sourceId: projection.sourceId,
    sourcePath: projection.sourcePath,
    title: projection.title.slice(0, 200),
    subtitle: projection.subtitle?.slice(0, 300) ?? null,
    cameFrom: projection.cameFrom.slice(0, 120),
    nominatorUid: projection.nominatorUid,
    city: projection.city,
    state: dismissal ? dismissedState : replied ? repliedState : projection.state,
    status,
    waitingSince: projection.waitingSince,
    updatedAt: nowIso,
    doneAt: status === "done" ? existing?.doneAt ?? projection.closedAt ?? nowIso : null,
    assigneeUid: status === "done" ? null : existing?.assigneeUid ?? null,
    snoozedUntil: status === "snoozed" ? existing?.snoozedUntil ?? null : null,
    recommendation: projection.recommendation,
    listingEvent: projection.listingEvent ?? null,
    dismissal,
    salesLead: projection.salesLead ?? projection.sourceKind === "walkthroughBooking",
    firstReply,
    followUpAt: existing?.followUpAt ?? null,
  });
}

/** Closes an item a person decided needs nothing more, remembering what it said. */
export function dismissedInboxItem(item: InboxItemDocument, byUid: string, note: string, now: Date): InboxItemDocument {
  const at = now.toISOString();
  return derived({...item, status: "done", state: dismissedState, doneAt: at, updatedAt: at, assigneeUid: null, snoozedUntil: null,
    dismissal: {byUid, at, note, stateBefore: item.state}});
}

/** Undoes a dismissal: the item waits again, saying what it said before. */
export function reopenedInboxItem(item: InboxItemDocument, now: Date): InboxItemDocument {
  return derived({...item, status: "waiting", state: item.dismissal?.stateBefore ?? item.state, doneAt: null,
    updatedAt: now.toISOString(), dismissal: null});
}

/** Records the first reply; a second one changes nothing. */
export function repliedInboxItem(item: InboxItemDocument, byUid: string, now: Date): InboxItemDocument {
  if (item.firstReply) return item;
  const at = now.toISOString();
  return derived({...item, updatedAt: at, state: item.sourceKind === "salesInboundIntent" ? repliedState : item.state,
    firstReply: {byUid, at, workingMinutes: workingMinutesBetween(Date.parse(item.waitingSince), now.getTime()), stateBefore: item.state}});
}

/** Takes the first reply back: it was opened but never sent, so the deadline runs again. */
export function unrepliedInboxItem(item: InboxItemDocument, now: Date): InboxItemDocument {
  return derived({...item, updatedAt: now.toISOString(), state: item.firstReply?.stateBefore ?? item.state, firstReply: null});
}

/** The item a source leaves behind when it is deleted. */
export function removedInboxItem(existing: InboxItemDocument, now: Date): InboxItemDocument {
  const nowIso = now.toISOString();
  return derived({...existing, status: "done", updatedAt: nowIso, doneAt: existing.doneAt ?? nowIso,
    assigneeUid: null, snoozedUntil: null, state: {code: "removed", label: "Removed", tone: "neutral"}});
}

/** Whether a write would change anything a person sees. */
export function sameInboxItem(left: InboxItemDocument, right: InboxItemDocument): boolean {
  return JSON.stringify({...left, updatedAt: ""}) === JSON.stringify({...right, updatedAt: ""});
}

function recommendationOf(value: unknown): InboxRecommendation | null {
  const entry = record(value);
  if (!entry || (entry.decision !== "approve" && entry.decision !== "reject")) return null;
  const byUid = text(entry.byUid);
  const at = iso(entry.at);
  if (!byUid || !at) return null;
  return {decision: entry.decision, byUid, at, note: text(entry.note) ?? ""};
}

const epoch = "1970-01-01T00:00:00.000Z";

/** ISO time from an ISO string, a Firestore Timestamp or its plain-object form. */
export function iso(value: unknown): string | null {
  if (typeof value === "string") {
    const parsed = Date.parse(value);
    return Number.isNaN(parsed) ? null : new Date(parsed).toISOString();
  }
  if (!value || typeof value !== "object") return null;
  const stamp = value as {toDate?: () => Date; _seconds?: unknown; seconds?: unknown; _nanoseconds?: unknown; nanoseconds?: unknown};
  if (typeof stamp.toDate === "function") return stamp.toDate().toISOString();
  const seconds = stamp._seconds ?? stamp.seconds;
  const nanos = stamp._nanoseconds ?? stamp.nanoseconds ?? 0;
  return typeof seconds === "number" && typeof nanos === "number" ?
    new Date(seconds * 1000 + Math.floor(nanos / 1e6)).toISOString() : null;
}

function cityOf(value: string | null | undefined): string | null {
  if (!value) return null;
  return marketForIdOrAlias(value)?.slug ?? value.slice(0, 80);
}

function eventDateLabel(value: string): string {
  return new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short", hour: "numeric", minute: "2-digit",
    timeZone: "Asia/Kolkata"}).format(new Date(value));
}

/** A link as a name: many organizers share one site, so its path counts. */
function pageOf(url: string | null): string | null {
  const host = hostOf(url);
  return host && url ? `${host}${new URL(url).pathname.replace(/\/+$/u, "")}`.slice(0, 120) : null;
}

function hostOf(url: string | null): string | null {
  if (!url) return null;
  try {
    return new URL(url).hostname.replace(/^www\./u, "");
  } catch {
    return null;
  }
}

function humanize(value: string | null): string | null {
  if (!value) return null;
  const words = value.replace(/([a-z0-9])([A-Z])/gu, "$1 $2").replace(/[_-]+/gu, " ").trim().toLowerCase();
  return words ? words[0].toUpperCase() + words.slice(1) : null;
}

function record(value: unknown): Data | null {
  return value && typeof value === "object" && !Array.isArray(value) ? value as Data : null;
}

function text(value: unknown): string | null {
  return typeof value === "string" && value.trim() ? value.trim() : null;
}

function strings(value: unknown): string[] {
  return Array.isArray(value) ? value.filter((entry): entry is string => typeof entry === "string") : [];
}

function nonNegative(value: unknown): number {
  return Number.isSafeInteger(value) && (value as number) >= 0 ? value as number : 0;
}
