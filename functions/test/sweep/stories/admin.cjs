"use strict";

// Work staff do in Admin that takes more than one step.

const fs = require("node:fs");
const path = require("node:path");
const {EVENT, HASH, ORGANIZER, newId} = require("./common.cjs");

/** The saved calendar page, with its event moved to a day still ahead. */
function datedPage(day) {
  const saved = path.resolve(__dirname, "../../../../operations/src/workflows/supply-intake/fixtures/pages/luma-organizer.html");
  return fs.readFileSync(saved, "utf8").replace(/\d{4}-\d{2}-\d{2}T(?=\d{2}:\d{2}:\d{2}\.000\+05:30)/gu, `${day.toISOString().slice(0, 10)}T`);
}

module.exports = {
  "someone writes to us on WhatsApp, and we answer": async ({step, put, stamp, now, check, lib, providers}) => {
    const {supportConversationId} = lib("domain/messaging/supportInbox/conversations.js");
    const contactAddress = "+919800000077", conversationId = supportConversationId("whatsapp", contactAddress);
    const account = {wabaId: "1000000001", phoneNumberId: "1000000002"};
    await put(`supportConversations/${conversationId}`, {schemaVersion: 1, conversationId, channel: "whatsapp", contactAddress, contactLabel: "•••• 0077", displayName: "Sample Person", uid: null, audience: "unknown", organizerId: null,
      subject: "WhatsApp", status: "open", ownerUid: null, waitingSince: stamp(now), lastInboundAt: stamp(now), lastOutboundAt: null, lastMessageAt: stamp(now), lastMessagePreview: "Where do we meet?", messageCount: 1, links: [], createdAt: stamp(now), updatedAt: stamp(now)});
    const secrets = providers.openSecrets({CATCH_WHATSAPP_ACCESS_TOKEN: {schema: "catch.whatsapp-sender-token/v1", ...account, accessToken: "sample-access"}});
    const whatsapp = providers.openWhatsapp();
    const settings = {CATCH_WHATSAPP_REPLIES_ENABLED: "true", CATCH_WHATSAPP_WABA_ID: account.wabaId, CATCH_WHATSAPP_PHONE_NUMBER_ID: account.phoneNumberId,
      CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION: secrets.version("CATCH_WHATSAPP_ACCESS_TOKEN"), CATCH_WHATSAPP_REPLY_GRAPH_VERSION: "v26.0"};
    const before = Object.fromEntries(Object.keys(settings).map((name) => [name, process.env[name]]));
    Object.assign(process.env, settings);
    try {
      await step("adminSendCatchWhatsappReply", "staff", {purpose: "supportConversation", conversationId, body: "At the main gate, from seven.", savedReplyId: null, clientRequestId: newId("answer")});
    } finally {
      for (const [name, value] of Object.entries(before)) value === undefined ? delete process.env[name] : process.env[name] = value;
    }
    // Asked twice with the same words, it is still one message.
    check(whatsapp.sent.length === 1, `one answer was written, and ${whatsapp.sent.length} went out`);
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
