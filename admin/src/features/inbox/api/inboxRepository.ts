import {brand} from "@catch/brand";
import {httpsCallable} from "../../../shared/api/httpsCallable";
import type {AdminListInboxItemsCallablePayload} from
  "../../../generated/contracts/adminListInboxItemsCallablePayload";
import type {AdminListInboxItemsCallableResponse} from
  "../../../generated/contracts/adminListInboxItemsCallableResponse";
import type {AdminGetInboxItemCallableResponse} from
  "../../../generated/contracts/adminGetInboxItemCallableResponse";
import type {AdminUpdateInboxItemCallablePayload} from
  "../../../generated/contracts/adminUpdateInboxItemCallablePayload";
import type {AdminUpdateInboxItemCallableResponse} from
  "../../../generated/contracts/adminUpdateInboxItemCallableResponse";
import type {AdminRecommendOrganizerClaimCallablePayload} from
  "../../../generated/contracts/adminRecommendOrganizerClaimCallablePayload";
import type {AdminRecommendOrganizerClaimCallableResponse} from
  "../../../generated/contracts/adminRecommendOrganizerClaimCallableResponse";
import type {AdminGetListingEventReviewCallableResponse} from
  "../../../generated/contracts/adminGetListingEventReviewCallableResponse";
import type {AdminPublishListingEventsCallablePayload} from
  "../../../generated/contracts/adminPublishListingEventsCallablePayload";
import type {AdminPublishListingEventsCallableResponse} from
  "../../../generated/contracts/adminPublishListingEventsCallableResponse";
import {decideAccessApplication, decideOrganizerClaim, getOrganizerClaimRequestDetails, listOrganizerDetails} from "../../../shared/api/adminApi";
import type {AdminNominateOrganizerCallablePayload} from
  "../../../generated/contracts/adminNominateOrganizerCallablePayload";
import type {AdminNominateOrganizerCallableResponse} from
  "../../../generated/contracts/adminNominateOrganizerCallableResponse";
import type {AdminApproveOrganizerListingCallablePayload} from
  "../../../generated/contracts/adminApproveOrganizerListingCallablePayload";
import type {AdminApproveOrganizerListingCallableResponse} from
  "../../../generated/contracts/adminApproveOrganizerListingCallableResponse";
import type {AdminGetOrganizerListingReviewCallableResponse} from
  "../../../generated/contracts/adminGetOrganizerListingReviewCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {updateWalkthrough, type WalkthroughUpdate} from "../../../shared/api/walkthroughsApi";
import {functions} from "../../../shared/api/firebaseFunctions";
import type {AdminOrganizerClaimRequestDetails} from "../../../shared/types/adminTypes";
import type {CatchReplyCommand, CatchReplyResult} from "../../../shared/contracts/catchWhatsappReplyContracts";
import {sampleClaimEvidence, sampleEventReviews, sampleInboxItems, sampleInboxJourneys as sampleJourneys, sampleLeads, sampleNow, sampleWalkthroughItem} from
  "../model/inboxSampleData";

export type InboxPage = AdminListInboxItemsCallableResponse;
export type InboxQuery = AdminListInboxItemsCallablePayload;
export type InboxScope = InboxQuery["scope"];
export type InboxType = NonNullable<InboxQuery["type"]>;
export type InboxItem = InboxPage["items"][number];
export type InboxItemDetail = AdminGetInboxItemCallableResponse;
export type JourneyStep = InboxItemDetail["journey"][number];
export type InboxUpdate = AdminUpdateInboxItemCallablePayload;
export type ClaimRecommendationInput = AdminRecommendOrganizerClaimCallablePayload;
export type ListingReviewDetail = AdminGetOrganizerListingReviewCallableResponse;
export type ListingReview = ListingReviewDetail["review"];
export type ListingApprovalInput = AdminApproveOrganizerListingCallablePayload;
export type ClaimEvidence = AdminOrganizerClaimRequestDetails;
export type ListingEventReview = AdminGetListingEventReviewCallableResponse;
export type ListingEventRef = NonNullable<InboxItem["listingEvent"]>;
export type ListingEventPublishInput = AdminPublishListingEventsCallablePayload;
export type NominationInput = AdminNominateOrganizerCallablePayload;
export type LeadFollowUpInput = Omit<Extract<CatchReplyCommand, {purpose: "hostLeadFollowUp"}>, "purpose">;

// The validators load on first call, not in the inbox chunk.
async function call<Request extends object, Response>(name: string, payload: Request): Promise<Response> {
  const {validateAdminCallableRequest, validateAdminCallableResponse} =
    await import("../../../generated/validators/adminCallableValidators")
      .then((validators) => validators.loadAdminCallableValidators(name));
  validateAdminCallableRequest(name, payload);
  const result = await httpsCallable<Request, Response>(functions, name)(payload);
  validateAdminCallableResponse(name, result.data);
  return result.data;
}

const sampleState = new Map([...sampleInboxItems, sampleWalkthroughItem].map((item) => [item.itemId, item]));
const sampleUpdates = new Map<string, JourneyStep[]>();
const sampleDismissedStates = new Map<string, InboxItem["state"]>();

const sampleHostLead = (item: InboxItem) => item.sourceKind === "salesInboundIntent" || item.sourceKind === "walkthroughBooking";

function samplePage(query: InboxQuery): InboxPage {
  const words = query.search?.toLowerCase().split(/\s+/u).filter(Boolean) ?? [];
  const items = [...sampleState.values()].filter((item) => (!query.leads || sampleHostLead(item)) &&
    words.every((word) => `${item.title} ${item.subtitle ?? ""}`.toLowerCase().includes(word)));
  const inScope = (item: InboxItem, scope: InboxScope) =>
    scope === "followUps" ? Boolean(item.followUpAt) && item.status !== "done" : scope === "mine" ? item.status === "waiting" && item.assigneeUid === "sample-owner" : item.status === scope;
  const scoped = items.filter((item) => inScope(item, query.scope) && (!query.city || item.city === query.city))
    .sort((left, right) => left.waitingSince.localeCompare(right.waitingSince));
  const count = (type: InboxType) => scoped.filter((item) => item.type === type).length;
  const waiting = items.filter((item) => inScope(item, "waiting"));
  const replied = items.flatMap((item) => item.firstReply ? [item.firstReply.workingMinutes] : []).sort((left, right) => left - right);
  return {
    generatedAt: new Date(sampleNow).toISOString(),
    scope: query.scope, type: query.type, city: query.city,
    items: scoped.filter((item) => !query.type || item.type === query.type).slice(0, query.limit),
    nextCursor: null,
    totals: {
      scopes: {waiting: waiting.length, mine: items.filter((item) => inScope(item, "mine")).length,
        snoozed: items.filter((item) => item.status === "snoozed").length,
        working: items.filter((item) => item.status === "working").length},
      types: {all: scoped.length, listing: count("listing"), event: count("event"), claim: count("claim"),
        enquiry: count("enquiry"), lead: count("lead"), access: count("access"), stuck: count("stuck"), takedown: count("takedown")},
    },
    oldestWaitingSince: waiting.sort((left, right) => left.waitingSince.localeCompare(right.waitingSince))[0]?.waitingSince ?? null,
    searchTruncated: false,
    replies: {overdue: items.filter((item) => item.replyDueAt && Date.parse(item.replyDueAt) < Date.now()).length,
      weekCount: replied.length, weekMedianMinutes: replied[Math.floor(replied.length / 2)] ?? null},
  };
}

/** One page of the inbox with real totals per scope and type. */
export async function listInboxItems(query: InboxQuery): Promise<InboxPage> {
  if (dataMode() !== "sample") return call("adminListInboxItems", query);
  return samplePage(query);
}

/** One item and every step it took. */
export async function getInboxItem(itemId: string): Promise<InboxItemDetail> {
  if (dataMode() !== "sample") return call("adminGetInboxItem", {itemId});
  const item = sampleState.get(itemId);
  if (!item) throw new Error("This inbox item was not found.");
  return {item, journey: [...(sampleJourneys[itemId] ?? []), ...(sampleUpdates.get(itemId) ?? [])],
    canWork: item.status !== "done", canDecideClaim: item.type === "claim", lead: item.status === "done" ? null : sampleLeads[itemId] ?? null};
}

/** Assign, unassign, snooze or wake an item. */
export async function updateInboxItem(input: InboxUpdate): Promise<AdminUpdateInboxItemCallableResponse> {
  if (dataMode() !== "sample") return call("adminUpdateInboxItem", input);
  const before = sampleState.get(input.itemId);
  if (!before) throw new Error("This inbox item was not found.");
  const dismissed = input.action === "dismiss";
  if (dismissed) sampleDismissedStates.set(before.itemId, before.state);
  const firstReply = input.action === "undoReply" ? null : input.action === "reply" ? before.firstReply ??
    {at: new Date().toISOString(), workingMinutes: 45, byName: "Sample owner"} : before.firstReply;
  const item: InboxItem = {...before, firstReply,
    ...(input.action === "reply" ? {state: {code: "replied", label: "Replied", tone: "neutral" as const}} :
      input.action === "undoReply" ? {state: sampleInboxItems.find((entry) => entry.itemId === input.itemId)?.state ?? before.state} : {}),
    replyDueAt: firstReply || dismissed ? null : sampleInboxItems.find((entry) => entry.itemId === input.itemId)?.replyDueAt ?? null,
    followUpAt: dismissed ? null : input.action === "followUp" ? input.followUpAt ?? null : before.followUpAt,
    ...(dismissed ? {status: "done" as const, state: {code: "dismissed", label: "Dismissed", tone: "neutral" as const},
      doneAt: new Date().toISOString()} : {}),
    ...(input.action === "reopen" ? {state: sampleDismissedStates.get(before.itemId) ?? before.state, doneAt: null} : {}),
    assigneeUid: input.action === "assign" ? input.assigneeUid : input.action === "unassign" ? null :
      input.action === "followUp" && input.followUpAt ? before.assigneeUid ?? "sample-owner" : before.assigneeUid,
    status: dismissed ? "done" : input.action === "snooze" ? "snoozed" : input.action === "wake" || input.action === "reopen" ? "waiting" : before.status,
    snoozedUntil: input.action === "snooze" ? input.snoozedUntil : input.action === "wake" ? null : before.snoozedUntil};
  sampleState.set(item.itemId, item);
  const titles = {assign: "Assigned", unassign: "Unassigned", snooze: "Snoozed", wake: "Back in the inbox",
    dismiss: "Dismissed", reopen: "Back in the inbox", reply: "Replied on WhatsApp", undoReply: "That reply wasn't sent",
    followUp: input.followUpAt ? "Follow-up set" : "Follow-up cleared"};
  sampleUpdates.set(item.itemId, [...(sampleUpdates.get(item.itemId) ?? []), {stepId: `staff-${Date.now()}`,
    occurredAt: new Date().toISOString(),
    title: dismissed && before.type === "lead" ? "Closed" : titles[input.action], detail: input.note, actorUid: "sample-owner", tone: "ink"}]);
  return {item};
}

/** What a claim's requester sent: who they are, how to reach them, their proof, and the page they want. */
export async function getClaimEvidence(requestId: string): Promise<ClaimEvidence> {
  if (dataMode() !== "sample") return (await getOrganizerClaimRequestDetails({requestId})).request;
  const evidence = sampleClaimEvidence[requestId];
  if (!evidence) throw new Error("Organizer claim request not found.");
  return evidence;
}

/** Ops recommend a claim; the owner decides it. */
export async function recommendOrganizerClaim(
  input: ClaimRecommendationInput
): Promise<AdminRecommendOrganizerClaimCallableResponse> {
  if (dataMode() !== "sample") return call("adminRecommendOrganizerClaim", input);
  const recommendation = {decision: input.decision, byUid: "sample-owner", at: new Date().toISOString(), note: input.note};
  const item = [...sampleState.values()].find((entry) => entry.type === "claim" && entry.sourceId === input.requestId);
  if (item) {
    sampleState.set(item.itemId, {...item, recommendation, state: {code: "recommended",
      label: input.decision === "approve" ? "Recommended: approve" : "Recommended: reject",
      tone: input.decision === "approve" ? "success" : "warning"}});
  }
  return {requestId: input.requestId, status: "pending", recommendation};
}

/** The owner approves or rejects a claim; the inbox item closes when the claim does. */
export async function decideClaim(input: {requestId: string; decision: "approve" | "reject"; decisionReason: string | null}) {
  const result = await decideOrganizerClaim(input);
  if (dataMode() === "sample") closeSampleItem("organizerClaimRequest", input.requestId,
    input.decision === "approve" ? "Approved" : "Rejected");
  return result;
}

/** Ops approve or deny launch access. */
export async function decideAccess(input: {applicationUid: string; decision: "approve" | "deny"; note: string}) {
  const result = await decideAccessApplication({...input, cohortId: null});
  if (dataMode() === "sample") closeSampleItem("accessApplication", input.applicationUid,
    input.decision === "approve" ? "Approved" : "Not selected yet");
  return result;
}

function closeSampleItem(kind: InboxItem["sourceKind"], sourceId: string, label: string) {
  const item = [...sampleState.values()].find((entry) => entry.sourceKind === kind && entry.sourceId === sourceId);
  if (item) sampleState.set(item.itemId, {...item, status: "done", doneAt: new Date().toISOString(),
    state: {code: "decided", label, tone: "success"}});
}

/** Confirms or cancels the walkthrough an item is about. The item closes when the booking changes. */
export async function settleWalkthrough(input: WalkthroughUpdate): Promise<void> {
  await updateWalkthrough(input);
  if (dataMode() === "sample") closeSampleItem("walkthroughBooking", input.bookingId,
    input.action === "confirm" ? "Confirmed on WhatsApp" : "Cancelled");
}

/** Asks Intake to build a new listing from what a person typed. A retry with the same request id changes nothing. */
export async function nominateOrganizer(input: NominationInput): Promise<void> {
  if (dataMode() === "sample") return;
  await call<NominationInput, AdminNominateOrganizerCallableResponse>("adminNominateOrganizer", input);
}

/** Organizers Catch lists, by name, to link an enquiry to. */
export async function searchOrganizers(query: string): Promise<Array<{organizerId: string; name: string; city: string | null}>> {
  const response = await listOrganizerDetails({query, limit: 10});
  return response.rows.map((row) => ({organizerId: row.organizerId, name: row.name, city: row.cityName}));
}

/**
 * Links a website or partner enquiry to the organizer it is about, which
 * opens a deal and a task in Sales. It names the revision the person read, so
 * a stale link is refused rather than applied.
 */
export async function linkEnquiry({expectedRevision, ...input}: {intentId: string; organizerId: string;
  /** The revision the open item was read at; looked up when the server didn't say. */
  expectedRevision?: number;
  /** The day staff said they'd follow up; the Sales task is due then. */
  followUpAt?: string}): Promise<void> {
  if (dataMode() === "sample") {
    closeSampleItem("salesInboundIntent", input.intentId, "Linked to a host");
    return;
  }
  await call("adminLinkSalesInboundIntent", {...input, requestId: crypto.randomUUID(),
    expectedRevision: expectedRevision ?? await enquiryRevision(input.intentId)});
}

async function enquiryRevision(intentId: string): Promise<number> {
  const page = await call<{status: string; limit: number}, {rows: Array<{intentId: string; revision: number}>}>(
    "adminListSalesInboundIntents", {status: "needs_identity_review", limit: 50});
  const intent = page.rows.find((row) => row.intentId === intentId);
  if (!intent) throw new Error("This enquiry is no longer waiting to be linked. Reload the inbox.");
  return intent.revision;
}

/**
 * Sends the approved follow-up template to a host lead from Catch's WhatsApp number. The server
 * allows it only when they have not written in 24 hours and no follow-up went to the number in 7
 * days; the same clientRequestId returns the first outcome rather than sending twice.
 */
export async function sendLeadFollowUp(input: LeadFollowUpInput): Promise<CatchReplyResult> {
  if (dataMode() !== "sample") {
    return call<CatchReplyCommand, CatchReplyResult>("adminSendCatchWhatsappReply", {purpose: "hostLeadFollowUp", ...input});
  }
  // Sample data has no WhatsApp: the send shows as a step on the lead.
  const item = [...sampleState.values()].find((entry) => entry.sourceKind === "salesInboundIntent" &&
    entry.sourceId === input.intentId);
  if (item) {
    sampleUpdates.set(item.itemId, [...(sampleUpdates.get(item.itemId) ?? []), {stepId: `whatsapp-${input.clientRequestId}`,
      occurredAt: new Date().toISOString(), title: "Sent the follow-up on WhatsApp",
      detail: `From ${brand.name}'s number; replies land in Support`, actorUid: "sample-owner", tone: "success"}]);
  }
  const operationId = `cwfollowup_${"0".repeat(64)}`;
  return {operationId, providerMessageId: "sample", deliveryStatus: "accepted", replayed: false,
    conversationId: `whatsapp-${"0".repeat(64)}`, messageId: operationId};
}

const sampleApprovals = new Map<string, AdminApproveOrganizerListingCallableResponse>();

/** One listing awaiting approval, with what a reviewer needs to approve it. */
export async function getListingReview(requestId: string): Promise<ListingReviewDetail> {
  if (dataMode() !== "sample") return call("adminGetOrganizerListingReview", {requestId});
  const item = sampleState.get(requestId) ?? [...sampleState.values()].find((entry) => entry.sourceId === requestId);
  return {canApprove: true, review: {
    requestId, listingWorkItemId: `work-item-${requestId}`, kind: "nomination", submittedByRole: "associate",
    submittedAt: item?.waitingSince ?? new Date(sampleNow).toISOString(), origin: "message_nomination",
    market: {slug: "mumbai", marketId: "in-mh-mumbai", label: "Mumbai · Maharashtra", open: true},
    suggestedSlug: (item?.title ?? "listing").toLowerCase().replace(/[^a-z0-9]+/gu, "-"),
    listing: {name: item?.title ?? "Listing", description: "Weekly social nights for people who would rather meet in person.",
      categories: ["run_clubs", "social"], links: [{platform: "luma", url: "https://lu.ma/moonmoth"}], gaps: [], eventCount: 3,
      researchNeeded: false, contentHash: "a".repeat(64), pageCount: 2, fetchedPageCount: 2},
    duplicateCheck: {verdict: "none", organizersCompared: 12, citySlug: "mumbai", truncated: false, candidates: []},
  }};
}

/** Publishes the listing unclaimed and noindex, hidden in the app, and opens its Sales work. */
export async function approveListing(input: ListingApprovalInput, requestId: string): Promise<AdminApproveOrganizerListingCallableResponse> {
  if (dataMode() !== "sample") return call("adminApproveOrganizerListing", input);
  const approval: AdminApproveOrganizerListingCallableResponse = sampleApprovals.get(input.listingWorkItemId) ?? {
    approvalId: `listing-${"0".repeat(40)}`, organizerId: "sample-moonmoth", organizerPath: "organizers/sample-moonmoth",
    created: true, publishStatus: "published", indexStatus: "noindex", appVisibility: "hidden",
    claimState: "unclaimed", salesOwnerUid: "sample-owner"};
  sampleApprovals.set(input.listingWorkItemId, approval);
  closeSampleItem("supplyIntakeRequest", requestId, "Approved and published");
  return approval;
}

/** One imported event of an approved listing, with what a reviewer must check to publish it. */
export async function getListingEventReview(ref: ListingEventRef): Promise<ListingEventReview> {
  if (dataMode() !== "sample") return call("adminGetListingEventReview", ref);
  const review = sampleEventReviews[ref.eventWorkItemId];
  if (!review) throw new Error("This event is no longer part of an approved listing.");
  return review;
}

/** Publishes the event on the organizer's page; a blocked one is reported, not written. */
export async function publishListingEvent(input: ListingEventPublishInput): Promise<AdminPublishListingEventsCallableResponse> {
  if (dataMode() !== "sample") return call("adminPublishListingEvents", input);
  const reviews = input.eventWorkItemIds.map((id) => sampleEventReviews[id]);
  for (const review of reviews) if (review?.event.eventId) closeSampleItem("externalEvent", review.event.eventId, "Published");
  return {intakeRequestId: input.intakeRequestId, organizerId: reviews[0]?.organizer.organizerId ?? null,
    executionMode: input.executionMode, counts: {published: input.eventWorkItemIds.length, wouldPublish: 0, alreadyPublished: 0, withdrawn: 0, blocked: 0},
    results: input.eventWorkItemIds.map((eventWorkItemId) => ({eventWorkItemId, eventId: sampleEventReviews[eventWorkItemId]?.event.eventId ?? null,
      blockers: [], outcome: "published" as const, receiptPath: null, idempotent: false}))};
}
