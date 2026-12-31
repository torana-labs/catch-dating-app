"use strict";

// Sales work, from finding a host to being paid by one. Every setting here is
// made up for the test.

const {HASH, ORGANIZER, newId} = require("./common.cjs");
const opportunityId = "opportunity000000001";


/** A host that may be written to: qualified, with a reviewed person and a source. */
async function qualifiedHost({step, days}) {
  await step("adminSaveSalesQualificationPolicy", "staff", {requestId: newId("qual"), expectedRevision: 0, policy: {policyId: "fit", version: "v1",
    rules: [{ruleId: "known", claimKey: "identity", sourceTypes: ["first_party", "public_web", "human_note"], confidence: ["high", "medium"], minimumCount: 1, distinctSignalIds: false, distinctSourceRoots: false, maxAgeDays: 90}]}});
  const person = await step("adminUpsertSalesContact", "staff", {requestId: newId("contact"), organizerId: ORGANIZER, expectedRevision: 0,
    contact: {displayName: "Sample Person"}, relationship: {role: "Founder", decisionInfluence: "decision_maker", primary: true, endpoints: [{kind: "email", value: "person@example.com", verificationStatus: "unverified"}]}});
  const contactId = person.contact.contactId;
  const source = (sourceType, more = {}) => ({requestId: newId("evidence"), organizerId: ORGANIZER, claimKey: "identity", signalId: "site", sourceType,
    sourceRef: `https://example.com/${sourceType}`, observedAt: days(-1), validThrough: days(60), confidence: "high", normalizedValue: "Runs a weekly social", excerpt: "A weekly social", basis: "observed", ...more});
  const {evidence} = await step("adminAddSalesEvidence", "staff", source("public_web"));
  const {evidence: other} = await step("adminAddSalesEvidence", "staff", source("first_party", {signalId: "note"}));
  const {evidence: reach} = await step("adminAddSalesEvidence", "staff", source("human_note", {contactId, claimKey: "other", signalId: "listed"}));
  await step("adminSetSalesContactability", "staff", {requestId: newId("ok"), organizerId: ORGANIZER, contactId, expectedRevision: person.relationship.revision, status: "draft_reviewed", reason: "Listed on their own page", evidenceId: reach.evidenceId});
  const {account} = await step("adminGetSalesAccount", "staff", {organizerId: ORGANIZER});
  await step("adminUpdateSalesAccount", "staff", {requestId: newId("fit"), organizerId: ORGANIZER, expectedRevision: account.revision, patch: {researchStatus: "qualified"}});
  return {contactId, evidence, other};
}

/** The approved words a message is put together from. */
async function approvedClauses({step, days}, evidenceId) {
  const ids = {};
  for (const [kind, text] of [["observation", "You run a weekly social in the city."], ["capability", "Guests can book and check in from one page."], ["cta", "Would a short call next week suit you?"]]) {
    const {clause} = await step("adminSaveSalesIntelligenceClause", "staff", {requestId: newId("clause"), clauseId: `story-${kind}`, organizerId: ORGANIZER, expectedRevision: 0, kind, text,
      evidenceIds: [evidenceId], validUntil: days(20), permission: "not_required"});
    await step("adminReviewSalesIntelligenceClause", "staff", {requestId: newId("approve"), clauseId: clause.clauseId, expectedRevision: clause.revision, decision: "approve"});
    ids[kind] = [clause.clauseId];
  }
  return ids;
}
const request = (host, ids, channel = "email") => ({organizerId: ORGANIZER, contactId: host.contactId, opportunityId, observationIds: ids.observation, capabilityIds: ids.capability,
  referenceIds: [], ctaIds: ids.cta, channel, purpose: "first_message"});

/** Someone outside the company who may write to this host. */
async function partnerAccess({step, days, PEOPLE}) {
  await step("registerSalesPartner", "stranger", {requestId: newId("join"), displayName: "Sample Partner", termsVersion: "referral-preview-v1"});
  const access = await step("adminGetSalesPartnerAccess", "staff", {organizerId: ORGANIZER});
  const offered = await step("adminAssignSalesPartner", "staff", {requestId: newId("offer"), organizerId: ORGANIZER, partnerUid: PEOPLE.stranger, expectedRevision: access.assignment?.revision ?? 0, nextAction: "Say hello", reviewAt: days(5), expiresAt: days(30), reason: "They know them", originatorUid: null});
  const taken = await step("decideSalesPartnerAssignment", "stranger", {requestId: newId("take"), organizerId: ORGANIZER, expectedRevision: offered.revision, decision: "accept", relationshipContext: "We met at an event", channel: "email"});
  return step("updateSalesPartnerAssignment", "stranger", {requestId: newId("update"), organizerId: ORGANIZER, expectedRevision: taken.revision, relationshipContext: "We met twice", channel: "email", nextAction: "Write", reviewAt: days(6)});
}

module.exports = {
  "a host is scored": async (t) => {
    const {step} = t;
    const host = await qualifiedHost(t);
    const {policy} = await step("adminGetSalesIntelligenceCatalog", "staff", {organizerId: ORGANIZER});
    const {schemaVersion, classification, policyRecordId, updatedAt, updatedBy, revision, ...reviewed} = policy;
    await step("adminSaveSalesIntelligencePolicy", "staff", {requestId: newId("scoring"), expectedRevision: revision, policy: reviewed});
    for (const {id} of policy.factors) {
      await step("adminSaveSalesFactorAssessment", "staff", {requestId: newId("factor"), organizerId: ORGANIZER, factorId: id, expectedRevision: 0, state: "known", value: 4, evidenceIds: [host.evidence.evidenceId], reason: null});
    }
    const {snapshot} = await step("adminGetSalesIntelligenceScore", "staff", {organizerId: ORGANIZER});
    if (snapshot.status !== "complete") throw new Error(`score is ${snapshot.status}`);
    await step("adminSaveSalesScoreSnapshot", "staff", {requestId: newId("score"), organizerId: ORGANIZER, expectedAccountRevision: snapshot.accountRevision, expectedPolicyRevision: snapshot.policyRevision});
    await step("adminRefreshSalesFitQueue", "staff", {organizerId: ORGANIZER, requestId: newId("fitq")});
    const {rows} = await step("adminRefreshSalesFitQueueBatch", "staff", {requestId: newId("fitbatch"), limit: 10});
    const row = rows.find(({organizerId}) => organizerId === ORGANIZER);
    if (row?.result !== "refreshed") throw new Error(`the batch says ${row?.reason ?? "nothing"}`);
    await step("adminListSalesFitQueue", "staff", {view: "ranked", limit: 25});
  },
  "a message is drafted, approved and sent": async (t) => {
    const {step, days, without} = t;
    await without("salesOutreachQueue"); // The practice host has a message out already.
    const host = await qualifiedHost(t);
    const ids = await approvedClauses(t, host.evidence.evidenceId);
    await step("adminSaveSalesOutreachPolicy", "staff", {requestId: newId("cap"), expectedRevision: 0, policy: {timeZone: "Asia/Kolkata", rampStartsOn: days(-10).slice(0, 10), startingDailyCap: 5, weeklyIncrease: 5, maximumDailyCap: 20, followUpDays: 4}});
    await step("adminBuildSalesOutreachInput", "staff", request(host, ids));
    const requestId = newId("draft");
    const made = await step("adminGenerateSalesOutreachDraft", "staff", {requestId, sourceRequest: request(host, ids)});
    await step("adminGetSalesOutreachDraftJob", "staff", {requestId});
    const {draftId, contentHash} = made.result;
    await step("adminGetSalesOutreachDraft", "staff", {draftId});
    await step("adminReviewSalesOutreachDraft", "staff", {requestId: newId("review"), draftId, expectedContentHash: contentHash, factualValidity: "verified", tone: "approved", channelReadiness: "manual_copy_only", decision: "approve"});
    await step("adminCopySalesOutreachDraft", "staff", {requestId: newId("copy"), draftId, expectedContentHash: contentHash});
    const next = await step("adminNextSalesOutreach", "staff", {requestId: newId("next"), limit: 5});
    if (!next.items.length) throw new Error(`nothing handed out: ${JSON.stringify(next.held)}`);
    const confirm = newId("sent");
    await step("adminConfirmSalesOutreach", "staff", {requestId: confirm, organizerId: ORGANIZER, draftId, outcome: "sent", occurredAt: new Date().toISOString()});
    await step("adminGetSalesReceipt", "staff", {requestId: confirm});
    await step("adminGetSalesFunnelReport", "staff", {since: days(-30)});
  },
  "a quote is agreed and paid": async (t) => {
    const {step, days, PEOPLE} = t;
    const host = await qualifiedHost(t);
    const deal = {motion: "first_workflow_pilot", stage: "commercial_discussion", ownerUid: PEOPLE.staff, nextStep: "Agree terms", nextStepAt: days(2)};
    const {opportunity} = await step("adminUpsertSalesOpportunity", "staff", {organizerId: ORGANIZER, requestId: newId("deal"), expectedRevision: 0, fields: deal});
    const at = {organizerId: ORGANIZER, opportunityId: opportunity.opportunityId};
    const {quote} = await step("adminReviseSalesQuote", "staff", {...at, requestId: newId("quote"), expectedRevision: 0, terms: {currency: "INR", amountMinor: 500000, billingCadence: "monthly", scope: "One city", validUntil: days(20), sourceFactRefs: [host.evidence.evidenceId]}});
    const approved = await step("adminApproveSalesQuote", "staff", {...at, requestId: newId("ok"), expectedRevision: quote.revision, termVersion: quote.termVersion, evidence: {evidenceId: host.evidence.evidenceId}});
    const accepted = await step("adminAcceptSalesQuote", "staff", {...at, requestId: newId("yes"), expectedRevision: approved.quote.revision, termVersion: quote.termVersion, evidence: {evidenceId: host.other.evidenceId}});
    const {attestation} = await step("adminAttestSalesHostSettlement", "staff", {...at, requestId: newId("paid"), expectedQuoteRevision: accepted.quote.revision, termVersion: quote.termVersion, amountMinor: 500000, currency: "INR", purpose: "host_subscription",
      receivedAt: days(-0.1), settlementMethod: "bank_transfer", settlementReference: "UTR 123456789", recipientAccountScope: "main account", servicePeriod: {startsAt: days(0), endsAt: days(30)}, evidence: {evidenceId: host.other.evidenceId}});
    await step("adminGetSalesCommercialDetail", "staff", at);
    const plan = {status: "draft", workflowId: "pilot", objective: "Two events", successMeasures: ["Two events run"], startsAt: days(1), endsAt: days(30), reviewEvidence: null, outcomeEvidence: null};
    let revision = 0;
    for (const change of [{}, {status: "reviewed", reviewEvidence: {evidenceId: host.evidence.evidenceId}}, {status: "active"}, {status: "completed", outcomeEvidence: {evidenceId: host.other.evidenceId}}]) {
      Object.assign(plan, change);
      await step("adminUpsertSalesPilotPlan", "staff", {...at, requestId: newId("pilot"), expectedRevision: revision++, plan: {...plan}});
    }
    await step("adminUpsertSalesOpportunity", "staff", {...at, requestId: newId("won"), expectedRevision: opportunity.revision, financeAttestationId: attestation.attestationId, fields: {...deal, stage: "closed_won", nextStep: null, nextStepAt: null}});
  },
  "a host's Sales records are erased": async ({step}) => {
    const {policy} = await step("adminReviewSalesPrivacyPolicy", "staff", {requestId: newId("policy"), expectedRevision: 0, sourceReference: "Retention note", sourceHash: HASH, financeReason: "Kept for tax", auditReason: "Kept for audit"});
    await step("adminRestrictSalesOrganizer", "staff", {organizerId: ORGANIZER, requestId: newId("restrict"), reason: "They asked"});
    const seen = await step("adminPreviewSalesPrivacyPlan", "staff", {organizerId: ORGANIZER});
    const {plan} = await step("adminReviewSalesPrivacyPlan", "staff", {organizerId: ORGANIZER, requestId: newId("plan"), restrictionRevision: seen.restrictionRevision, policyHash: policy.policyHash, inventoryHash: seen.inventoryHash, expectedActivePlanId: null});
    for (let cursor = 0; cursor < plan.itemCount;) {
      const {batch} = await step("adminApplySalesPrivacyBatch", "staff", {organizerId: ORGANIZER, planId: plan.planId, requestId: newId("batch"), expectedCursor: cursor});
      cursor = batch.nextCursor;
    }
  },
  "a partner writes to a host they know": async (t) => {
    const {step} = t;
    const host = await qualifiedHost(t);
    const ids = await approvedClauses(t, host.evidence.evidenceId);
    const changed = await partnerAccess(t);
    const at = {organizerId: ORGANIZER, expectedAssignmentRevision: changed.revision};
    await step("getSalesPartnerPreparation", "stranger", at);
    await step("getSalesPartnerDemoReviews", "stranger", at);
    const requestId = newId("draft");
    const made = await step("generateSalesPartnerOutreach", "stranger", {requestId, sourceRequest: request(host, ids), expectedAssignmentRevision: changed.revision});
    await step("getSalesPartnerOutreachJob", "stranger", {requestId, ...at});
    const {draftId, contentHash} = made.result;
    const draft = {...at, draftId};
    await step("getSalesPartnerOutreachDraft", "stranger", draft);
    await step("reviewSalesPartnerOutreachDraft", "stranger", {requestId: newId("review"), ...draft, expectedContentHash: contentHash, factualValidity: "verified", tone: "approved", channelReadiness: "manual_copy_only"});
    await step("copySalesPartnerOutreachDraft", "stranger", {requestId: newId("copy"), ...draft, expectedContentHash: contentHash});
    await step("recordSalesPartnerManualSend", "stranger", {requestId: newId("sent"), ...draft, expectedContentHash: contentHash, channel: "email", occurredAt: new Date().toISOString(), attestation: "i_manually_sent_this_reviewed_draft"});
  },
  "a partner may use approved wording for a while": async (t) => {
    const {step, days, PEOPLE} = t;
    const host = await qualifiedHost(t);
    const ids = await approvedClauses(t, host.evidence.evidenceId);
    await partnerAccess(t);
    const scope = {partnerUid: PEOPLE.stranger, organizerId: ORGANIZER, campaignId: "spring-launch", channel: "email", assetIds: [...ids.capability, ...ids.cta]};
    const seen = await step("adminPreviewSalesPartnerMarketing", "staff", scope);
    await step("adminApproveSalesPartnerMarketing", "staff", {...scope, requestId: newId("allow"), expectedMembershipRevision: seen.expectedMembershipRevision,
      expectedGrantRevision: seen.expectedGrantRevision, sourceHash: seen.sourceHash, expiresAt: days(5), reason: "They asked"});
    const {permissions: [grant]} = await step("getSalesPartnerWorkspace", "stranger", {});
    const {assets} = await step("getSalesPartnerMarketingAssets", "stranger", {grantId: grant.grantId, expectedGrantRevision: grant.revision});
    if (assets.length !== 2) throw new Error(`the partner sees ${assets.length} pieces of wording`);
    const access = await step("adminGetSalesPartnerAccess", "staff", {organizerId: ORGANIZER});
    await step("adminRevokeSalesPartnerMarketing", "staff", {requestId: newId("end"), partnerUid: PEOPLE.stranger, grantId: grant.grantId,
      expectedMembershipRevision: access.membership.revision, expectedGrantRevision: grant.revision, reason: "It ended"});
    const after = await step("getSalesPartnerWorkspace", "stranger", {});
    if (after.permissions.length) throw new Error("the partner still sees wording that ended");
  },
  "a host tries a demo and keeps the form": async (t) => {
    const {step, days} = t;
    const gate = await step("adminGetSalesDemoCapability", "staff", {});
    const at = {blueprintId: "story-demo"};
    const form = {title: "Sign up", description: "", conditional: false, sections: [{title: "You", questions: [{label: "Your name", helpText: "", kind: "shortText", required: true, options: []}]}]};
    const saved = await step("adminSaveSalesDemoBlueprint", "staff", {...at, requestId: newId("save"), expectedRevision: 0, organizerId: ORGANIZER, candidateId: null, opportunityId, evidenceRevision: gate.evidenceRevision,
      preview: {brandName: "Sample", headline: "Your sign-up, sorted", scenario: "A weekly social", steps: ["Review", "Reply", "Admit"], retainedTools: [], limitations: ["Sample data only"], cta: "Try it"},
      formCapabilityReview: {questionTypes: "exact", branching: "manual", requiredFields: "exact", scoringApproval: "manual", uploads: "manual"},
      fieldMappings: [{sourceField: "Name", catchField: "Name", disposition: "exact"}], setupPlan: {mode: "imported", requirements: [], form}});
    const reviewed = await step("adminReviewSalesDemoBlueprint", "staff", {...at, requestId: newId("review"), expectedRevision: saved.revision});
    await partnerAccess(t);
    const share = await step("adminGetSalesDemoPartnerReview", "staff", at);
    const shared = {requestId: newId("share"), ...at, expectedBlueprintRevision: share.blueprintRevision, expectedSharingRevision: share.sharingRevision, partnerUid: share.partnerUid,
      expectedAssignmentRevision: share.assignmentRevision, expectedPreviewHash: share.previewHash, decision: "share", expiresAt: share.maximumExpiresAt};
    await step("adminShareSalesDemoPartnerReview", "staff", shared);
    await step("proposeSalesPartnerDemoWording", "stranger", {requestId: newId("words"), organizerId: ORGANIZER, expectedAssignmentRevision: share.assignmentRevision, ...at, expectedPreviewHash: share.previewHash, expectedProposalRevision: share.proposalRevision,
      wording: {headline: "Sign-up, sorted", scenario: "A weekly social", cta: "Try it now"}});
    const {invitationId, grantToken} = await step("adminIssueSalesDemoInvitation", "staff", {...at, requestId: newId("invite"), blueprintRevision: reviewed.revision, contactBinding: {kind: "email", value: "owner@example.com"}, expiresAt: days(5), sessionCap: 2});
    await step("getSalesDemoPreview", "owner", {invitationId, grantToken});
    let session = await step("startSalesDemo", "owner", {invitationId, grantToken, requestId: newId("start")});
    const on = {sessionId: session.sessionId, grantToken};
    for (const [action, choice] of [["reviewApplication", "approve"], ["prepareReply", "welcome"], ["admitGuest"]]) {
      session = await step("advanceSalesDemo", "owner", {...on, requestId: newId("next"), expectedRevision: session.revision, action, ...(choice ? {choice} : {})});
    }
    await step("getSalesDemoSession", "owner", on);
    const {setupHash} = await step("getSalesDemoSetup", "owner", on);
    const {continuationId} = await step("createSalesDemoContinuation", "owner", on);
    await step("getSalesDemoContinuation", "owner", {continuationId});
    await step("prepareSalesDemoContinuationForm", "owner", {continuationId, setupHash});
    await step("prepareSalesDemoFormDraft", "owner", {...on, setupHash});
  },
  "a list of hosts is imported": async ({step}) => {
    const packet = {sourceId: "story-list", contentHash: HASH, mappingVersion: "v1"};
    const rows = [{sourceRowId: "row-1", organizerId: ORGANIZER, name: "Sample Host", researchStatus: "needs_research", originalCells: [{column: "Notes", value: "Met them at an event"}]}];
    const seen = await step("adminPreviewSalesImport", "staff", {...packet, rows});
    const applied = await step("adminApplySalesImport", "staff", {...packet, rows, requestId: newId("import"), previewHash: seen.previewHash});
    const history = {...packet, promotionVersion: "v1", rows: [{importId: applied.importId, sourceRowId: "row-1", organizerId: ORGANIZER, disposition: "promoted", reason: "Worth keeping",
      entries: [{sourceColumn: "Notes", sourceValue: "Met them at an event", kind: "observation", occurredAt: null, dateSourceColumn: null, dateSourceValue: null}]}]};
    const past = await step("adminPreviewSalesImportHistory", "staff", history);
    await step("adminApplySalesImportHistory", "staff", {...history, requestId: newId("history"), previewHash: past.previewHash});
  },
};
