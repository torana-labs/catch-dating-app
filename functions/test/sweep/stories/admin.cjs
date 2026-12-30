"use strict";

// Work staff do in Admin that takes more than one step.

const fs = require("node:fs");
const path = require("node:path");
const {PHONES} = require("../world.cjs");
const {EVENT, HASH, ORGANIZER, newId} = require("./common.cjs");

/** The saved calendar page, with its event moved to a day still ahead. */
function datedPage(day) {
  const saved = path.resolve(__dirname, "../../../../operations/src/workflows/supply-intake/fixtures/pages/luma-organizer.html");
  return fs.readFileSync(saved, "utf8").replace(/\d{4}-\d{2}-\d{2}T(?=\d{2}:\d{2}:\d{2}\.000\+05:30)/gu, `${day.toISOString().slice(0, 10)}T`);
}

/** Has BigQuery answer with these rows, by table; a column the query names and the row lacks stops the story. */
function numbersFrom({provider, swap, lib}, tables) {
  const {defaultBigQueryClient} = lib("platform/services/bigQuery.js");
  swap(defaultBigQueryClient.auth, "getClient", async () => ({getRequestHeaders: async () => new Headers({authorization: "Bearer sample"})}));
  provider("bigquery.googleapis.com", ({body: {query}}) => {
    const table = Object.keys(tables).find((name) => query.includes(`.${name}\``));
    if (!table) throw new Error(`no numbers for ${query.match(/FROM \S+/u)?.[0]}`);
    // Each line of the SELECT names its column last: "SUM(x) AS name," or "name,".
    const names = query.slice(0, query.indexOf("FROM `")).split("\n").map((line) => line.match(/(?:\bAS |^ {2})([A-Za-z]+),?$/u)?.[1]).filter(Boolean);
    return {jobComplete: true, schema: {fields: names.map((name) => ({name}))}, rows: tables[table].map((row) => ({f: names.map((name) => {
      if (!(name in row)) throw new Error(`${table} was asked for ${name}`);
      // BigQuery writes whole numbers as text.
      return {v: typeof row[name] === "number" ? String(row[name]) : row[name]};
    })}))};
  });
}

const zeros = (names) => Object.fromEntries(names.split(" ").map((name) => [name, 0]));

/** Catch's own WhatsApp number, switched on for one story; returns what it was asked to send. */
function ownNumber({settings, provider}) {
  const wabaId = "1001", phoneNumberId = "2002", sent = [];
  settings({CATCH_WHATSAPP_REPLIES_ENABLED: "true", CATCH_WHATSAPP_WABA_ID: wabaId, CATCH_WHATSAPP_PHONE_NUMBER_ID: phoneNumberId, CATCH_WHATSAPP_REPLY_GRAPH_VERSION: "v23.0",
    CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION: `projects/${process.env.GCLOUD_PROJECT}/secrets/CATCH_WHATSAPP_ACCESS_TOKEN/versions/1`});
  provider("secretmanager.googleapis.com", () => [{payload: {data: JSON.stringify({schema: "catch.whatsapp-sender-token/v1", wabaId, phoneNumberId, accessToken: "sample-token"})}}]);
  provider("graph.facebook.com", ({body}) => {
    sent.push(body);
    return {messaging_product: "whatsapp", contacts: [{input: body.to, wa_id: body.to}], messages: [{id: `wamid.story${sent.length}`}]};
  });
  return {sent, scope: {wabaId, phoneNumberId}};
}

module.exports = {
  "staff read an organizer's numbers": async (t) => {
    const {step, check, db, now} = t;
    const today = new Date(now.getTime() + 330 * 60000).toISOString().slice(0, 10);
    const row = {...zeros("waitlistedCount checkoutStartedCount checkoutDropoffCount paymentCompletedCount paymentFailedCount paymentRefundedCount reviewCount ratingTotal verifiedReviewCount publicReviewCount ownerResponseCount demandCount inviteOpenCount mutualMatchCount chatStartedCount repeatAttendeeCount searchAppearances organizerSaves eventSaves contactClicks claimClicks outboundClicks linkClicks"),
      date: today, organizerId: ORGANIZER, organizerName: null, eventId: EVENT, eventTitle: null, eventStartTime: null, eventStatus: "active", capacityLimit: 20, bookedCount: 8, checkedInCount: 6, grossRevenueMinor: 120000, currency: "INR",
      listingViews: 40, eventViews: 12, outboundBookingClicks: null};
    numbersFrom(t, {mart_host_event_daily: [row], mart_host_link_daily: [{organizerId: ORGANIZER, linkId: "link1", trafficSource: "instagram", linkClicks: 3}]});
    const card = ({summaryCards}, id) => summaryCards.find((entry) => entry.id === id)?.value;
    for (const [what, payload] of [["organizer", {organizerId: ORGANIZER}], ["event", {eventId: EVENT}], ["whole platform", {}]]) {
      const answer = await step("adminGetHostAnalytics", "staff", {rangePreset: "30d", granularity: "day", timezone: "Asia/Kolkata", ...payload});
      check(card(answer, "bookings") === 8 && card(answer, "listingViews") === 40, `the ${what}'s numbers are not the ones we keep: ${JSON.stringify(answer.summaryCards).slice(0, 400)}`);
    }
    const audits = await db.collection("adminAuditLogs").where("action", "==", "adminGetHostAnalytics").get();
    check(audits.size >= 3, "reading an organizer's numbers leaves no trace");
  },
  "staff read one person's numbers": async (t) => {
    const {step, check, PEOPLE, now, db} = t;
    const row = {...zeros("privateInterestSentCount chatStartedReceivedCount chatMessageSentCount chatMessageReceivedCount feedbackSubmittedCount uniqueProfileViewerCount profileDwellMs photoImpressionCount photoDwellMs topPhotoScore appActiveMinutes appEventCount outgoingLikeCount incomingLikeCount privateInterestReceivedCount matchCount chatStartedSentCount"),
      date: now.toISOString().slice(0, 10), uid: PEOPLE.guest, eventsBookedCount: 3, eventsAttendedCount: 2, profileViewCount: 5, topPhotoId: null, dataCompletenessScore: 1};
    const ask = () => step("adminGetUserAnalytics", "staff", {userId: PEOPLE.guest, rangePreset: "7d"});
    numbersFrom(t, {mart_user_analytics_daily: [row]});
    check((await ask()).connectionSummary.eventsAttended === 2, "the person's events are missing");
    // The guest sees the same numbers in the app.
    check((await step("getUserAnalytics", "guest", {rangePreset: "7d"})).connectionSummary.eventsAttended === 2, "the guest's own numbers differ");
    // Someone new has no rows at all.
    numbersFrom(t, {mart_user_analytics_daily: []});
    check((await ask()).connectionSummary.eventsAttended === 0, "someone with no numbers yet has some");
    const audits = await db.collection("adminAuditLogs").where("action", "==", "adminGetUserAnalytics").get();
    check(audits.docs.some((doc) => doc.data().targetPath === `users/${PEOPLE.guest}/analytics`), "reading a person's numbers leaves no trace");
  },
  "staff answer someone on WhatsApp, until they say stop": async (t) => {
    const {step, refuses, check, put, db, now, stamp, lib} = t;
    const {sent, scope} = ownNumber(t);
    const {supportConversationId} = lib("domain/messaging/supportInbox/conversations.js");
    const [practice] = (await db.collection("supportConversations").limit(1).get()).docs;
    const conversationId = supportConversationId("whatsapp", PHONES.guest);
    await put(`supportConversations/${conversationId}`, {...practice.data(), conversationId, channel: "whatsapp", contactAddress: PHONES.guest, status: "open", expiresAt: null, lastInboundAt: stamp(new Date(now.getTime() - 60000))});
    const reply = (body) => ({purpose: "supportConversation", conversationId, clientRequestId: newId("reply"), body, savedReplyId: null});
    const {messageId} = await step("adminSendCatchWhatsappReply", "staff", reply("The doors open at seven."), {unsure: "couldn't confirm whether WhatsApp got this"});
    check(sent.length === 1 && sent[0].text.body === "The doors open at seven.", `one reply was sent ${sent.length} times`);
    const kept = (await db.doc(`supportConversations/${conversationId}/messages/${messageId}`).get()).data();
    check(kept?.providerMessageId === "wamid.story1", "the reply isn't in the conversation");
    const {catchEndpointHash, catchStopId} = lib("domain/messaging/catchMessaging/whatsappReply.js");
    await put(`catchWhatsappEndpointStops/${catchStopId(scope, catchEndpointHash(PHONES.guest))}`, {stopped: true});
    await refuses("adminSendCatchWhatsappReply", "staff", reply("One more thing."), "stop messaging them");
    check(sent.length === 1, "someone who said stop got another message");
  },
  "staff follow up with someone who asked about hosting": async (t) => {
    const {step, refuses, check, put, db} = t;
    const {sent} = ownNumber(t);
    const [practice] = (await db.collection("salesInboundIntents").limit(1).get()).docs;
    const intentId = HASH, phone = "+919800000099";
    await put(`salesInboundIntents/${intentId}`, {...practice.data(), intentId, source: "meta_lead_ad", status: "needs_identity_review", fullName: "Sample Lead", phone});
    const ask = () => ({purpose: "hostLeadFollowUp", intentId, clientRequestId: newId("follow")});
    await step("adminSendCatchWhatsappReply", "staff", ask(), {unsure: "couldn't confirm whether WhatsApp got this"});
    check(sent.length === 1 && sent[0].template?.name === "host_lead_follow_up", `the follow-up was sent ${sent.length} times`);
    await refuses("adminSendCatchWhatsappReply", "staff", ask(), "one a week at most");
    check(sent.length === 1, "a second follow-up went out in the same week");
  },
  "each kind of safety item is opened": async ({step, db, put, now}) => {
    const at = now.getTime() - 60000;
    const [practice] = (await db.collection("eventAssistanceCases").limit(1).get()).docs;
    await put(practice.ref.path, {...practice.data(), receivedAt: at, category: "comfortSafety", owner: "authorizedSafetyOperator", sourceGeneration: HASH, attendeeGeneration: HASH, handling: {revision: 0, assigneeUid: null, updatedAt: at, resolution: null}});
    for (const collection of ["reports", "moderationFlags", "eventSafetyReports", "eventAssistanceCases"]) {
      const [doc] = (await db.collection(collection).limit(1).get()).docs;
      if (!doc) throw new Error(`no practice ${collection}`);
      await step("adminGetSafetyTriageDetails", "staff", {targetPath: doc.ref.path});
    }
  },
  "the command line records what it did": async ({step}) => {
    const run = {executionId: "11111111-1111-4111-8111-111111111111", actionId: "access.get", callable: "adminGetAccessApplicationDetails", requestHash: HASH};
    await step("adminRecordActionExecution", "staff", {...run, status: "started"});
    await step("adminRecordActionExecution", "staff", {...run, status: "succeeded", responseHash: "b".repeat(64)});
  },
  "a message budget is approved and applied": async ({step, put, now, lib}) => {
    const {rcsTestConfig} = lib("domain/live/eventSuccess/operations/rcsTestFixtures.js");
    const sender = {...rcsTestConfig(), senderId: "rcs-story"}, at = now.getTime();
    sender.activation = {...sender.activation, approvedAt: at - 1000, validUntil: at + 86400000 * 3};
    sender.quote = {...sender.quote, validUntil: at + 86400000 * 3};
    await put("eventAssistanceRcsSenders/rcs-story", sender);
    const about = {organizerId: ORGANIZER, eventId: EVENT, routeId: "catchEventRcs", senderId: sender.senderId, purpose: "planChanged"};
    const {review} = await step("adminReviewEventMessagingBudget", "staff", about);
    const decided = await step("adminDecideEventMessagingBudget", "staff", {requestId: newId("budget"), ...about, expectedRevision: 0, expectedRuntimeSourceHash: review.runtime.sourceHash,
      expectedSenderReviewHash: review.sender.reviewHash, expectedBudgetSourceHash: review.budgets.sourceHash, note: "Enough for one evening",
      decision: {kind: "approve", currency: review.budgets.currency, eventLimitMicros: 3000000, senderDayLimitMicros: 5000000, validUntil: at + 86400000}});
    await step("adminApplyEventMessagingBudget", "staff", {requestId: newId("apply"), decisionId: decided.decisionId, expectedDecisionRevision: decided.revision, note: "Go"});
  },
  "a staff member connects an assistant": async ({step, put, now, backstage, stamp, lib}) => {
    const oauthClientId = "storyOauthClient000000001";
    await put(`assistantOAuthClients/${oauthClientId}`, {schemaVersion: 1, classification: "sales_private", oauthClientId, clientName: "Sample Assistant", redirectUris: ["https://example.com/callback"], createdAt: stamp(now), lastUsedAt: stamp(now)});
    const ask = async (requestId) => put(`assistantOAuthRequests/${requestId}`, {schemaVersion: 1, classification: "sales_private", requestId, oauthClientId, clientName: "Sample Assistant",
      redirectUri: "https://example.com/callback", codeChallenge: "c".repeat(43), state: "s", scope: "sales.assistant", resource: "https://example.com/mcp", issuer: "https://example.com", status: "pending",
      clientId: null, decidedBy: null, decidedAt: null, createdAt: stamp(now), expiresAt: stamp(new Date(now.getTime() + 86400000))});
    const access = {permissions: ["draft"], adminPermissions: [], organizerIds: [ORGANIZER]};
    await ask("storyRequest00000000000001");
    await step("adminGetAssistantConnection", "staff", {requestId: "storyRequest00000000000001"});
    await step("adminDecideAssistantConnection", "staff", {requestId: "storyRequest00000000000001", decision: "approve", access});
    // Someone who isn't an Owner asks for the same, so the Owner answers.
    const uid = "supportSweepPerson01";
    await require("firebase-admin/auth").getAuth().createUser({uid, displayName: "Sample colleague", customClaims: {admin: true}});
    await ask("storyRequest00000000000002");
    const asked = await backstage(() => lib("surfaces/admin/agentDoor/connect.js").answerConnection(lib("surfaces/admin/agentDoor/deps.js").staffDoorDeps(), {uid, roles: ["admin"]}, {requestId: "storyRequest00000000000002", decision: "approve", access}));
    if (!asked.askedOwner) throw new Error("the Owner was not asked");
    const {approvals} = await step("adminListAssistantRequests", "staff", {});
    const {approvalId, previewHash} = approvals.find((entry) => entry.agentName === "Sample Assistant");
    await step("adminDecideAssistantRequest", "staff", {approvalId, decision: "approve", previewHash});
  },
  "a host's first message is prepared and approved": async ({step, db, days, now, without, lib}) => {
    for (const name of ["salesOutreachQueue", "salesOutreachDrafts", "salesOutreachProposals", "salesActivities"]) await without(name);
    await step("adminGetSalesAccount", "staff", {organizerId: ORGANIZER});
    await step("adminSaveSalesQualificationPolicy", "staff", {requestId: newId("qual"), expectedRevision: 0, policy: {policyId: "fit", version: "v1",
      rules: [{ruleId: "known", claimKey: "identity", sourceTypes: ["public_web"], confidence: ["high"], minimumCount: 1, distinctSignalIds: false, distinctSourceRoots: false, maxAgeDays: 90}]}});
    await step("adminSaveSalesOutreachTemplates", "staff", {requestId: newId("words"), expectedRevision: Number((await db.doc("salesSettings/outreachTemplates").get()).data()?.revision ?? 0),
      templates: [{templateId: "pitch", kind: "capability", text: "Guests can book and check in from one page.", offer: null}, {templateId: "ask", kind: "cta", text: "Would a short call suit you?", offer: null}]});
    const {proposeOutreach} = lib("domain/sales/salesIntelligence/outreachProposals.js");
    const propose = (n, observation) => proposeOutreach({db, now: () => now, authorize: async () => {}}, {uid: "staffSweepPerson00001", roles: ["admin"]}, {organizerId: ORGANIZER, requestId: `story-propose-${n}`,
      evidence: [{claimKey: "identity", signalId: "site", sourceType: "public_web", sourceRef: "https://example.com/about", observedAt: days(-1), confidence: "high", excerpt: "A weekly social", basis: "observed"}],
      message: {observation, evidenceIndexes: [0], capabilityTemplateId: "pitch", ctaTemplateId: "ask"}});
    const first = await propose(1, "You run a weekly social in the city.");
    if (first.status !== "waiting") throw new Error(JSON.stringify(first));
    const {proposals} = await step("adminListSalesOutreachProposals", "staff", {});
    const row = proposals.find((entry) => entry.proposalId === first.proposalId);
    await step("adminReviewSalesOutreachProposal", "staff", {requestId: newId("edit"), proposalId: row.proposalId, expectedContentHash: row.contentHash, decision: "edit", observation: "You host a weekly social."});
    const {contentHash} = (await db.doc(`salesOutreachProposals/${row.proposalId}`).get()).data();
    await step("adminReviewSalesOutreachProposal", "staff", {requestId: newId("yes"), proposalId: row.proposalId, expectedContentHash: contentHash, decision: "approve", recipient: row.recipient ?? null});
  },
  "a nominated organizer is listed with its events": async ({step, put, db, now, backstage, lib}) => {
    const page = datedPage(new Date(now.getTime() + 20 * 86400000));
    const [url] = page.match(/https:\/\/luma\.com\/[a-z]+(?=")/u);
    const requestId = "story-nomination-1", clock = () => now;
    const request = {schemaVersion: 1, requestId, kind: "nomination", market: "mumbai", seed: {name: "Sample Evenings", urls: [url], notes: null, categories: ["tech"]},
      submittedBy: {role: "associate", uid: "associate-1", partnerId: null}, submittedAt: now.toISOString(), origin: null};
    const {packagedIntake, runSupplyIntake} = lib("domain/supply/supplyIntake/runtime.js");
    const {importShadowProjection, FirestoreShadowProjectionWriter} = lib("platform/operations/projectionImporter.js");
    const runtime = await packagedIntake();
    const pageSource = new runtime.StaticPageSource({pages: {[url]: page}, policy: await runtime.loadSupplyAcquisitionPolicy(), clock});
    const result = await runSupplyIntake({request, pageSource, now: clock});
    await backstage(() => importShadowProjection({input: result.projection, apply: true, writer: new FirestoreShadowProjectionWriter(db)}));
    await put(`supplyIntakeRequests/${requestId}`, {schemaVersion: 1, requestId, request, attempts: 1, leaseUntil: null, failure: null, approval: null, createdAt: now.toISOString(), updatedAt: now.toISOString(), status: "completed",
      result: {runId: result.runId, listingId: result.listing.listingId, listingWorkItemId: result.listingWorkItemId, eventWorkItemIds: result.eventWorkItemIds, listingContentHash: result.listing.contentHash, gaps: [], researchNeeded: false,
        eventCount: result.eventWorkItemIds.length, stoppedReason: null, artifactHash: HASH, snapshotRefs: [], captureReceipts: []}});
    await step("adminGetOrganizerListingReview", "staff", {requestId});
    const yes = (names) => Object.fromEntries(names.split(" ").map((name) => [name, true]));
    await step("adminApproveOrganizerListing", "staff", {requestId: newId("list"), listingWorkItemId: result.listingWorkItemId, contentHash: result.listing.contentHash, name: "Sample Evenings", publicSlug: "sample-evenings-story", marketId: "in-mh-mumbai", organizerType: "community",
      checklist: yes("identityReviewed surfaceInventoryReviewed ownerSafeCopyReviewed marketScopeReviewed mediaRightsReviewed crawlDisabledReviewed claimTargetReviewed takedownPathReviewed impersonationReviewed cityEvidenceReviewed formatsReviewed datingFramingReviewed personalDataReviewed"),
      formats: ["runClubs"], note: "Checked the calendar against the description."});
    const [eventWorkItemId] = result.eventWorkItemIds;
    await step("adminGetListingEventReview", "staff", {intakeRequestId: requestId, eventWorkItemId});
    const publish = {intakeRequestId: requestId, eventWorkItemIds: [eventWorkItemId], reviewNote: "Looks right", checklist: yes("outboundLinksReviewed noCatchBookingPaymentsWaitlist ownerSafeCopyReviewed"), blockerResolutions: []};
    for (const executionMode of ["dry_run", "apply"]) {
      await step("adminPublishListingEvents", "staff", {...publish, executionMode, idempotencyKey: newId("publish")});
    }
  },
};
