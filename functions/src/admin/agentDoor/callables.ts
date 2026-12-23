import type {CallableRequest} from "firebase-functions/v2/https";

// The callable behind each staff agent tool, by name. The tool list is
// generated from the admin action catalog (shared/generated/
// adminActionCatalog.ts); door.test.ts fails when a tool has no callable
// here. Each module loads on its first call, so a cold start doesn't load
// all of Admin.

export interface AdminCallable {
  run(request: CallableRequest<unknown>): unknown;
}

type Loaders = Record<string, () => Promise<AdminCallable>>;

function from<K extends string>(load: () => Promise<
  Record<K, AdminCallable>>, names: readonly K[]): Loaders {
  return Object.fromEntries(names.map((name) =>
    [name, async () => (await load())[name]]));
}

export const ADMIN_AGENT_CALLABLES: Loaders = {
  ...from(() => import("../accessApplications.js"), [
    "adminDecideAccessApplication", "adminGetAccessApplicationDetails",
  ]),
  ...from(() => import("../adminActionExecutions.js"), [
    "adminListActionExecutions",
  ]),
  ...from(() => import("../adminUserRoles.js"), [
    "adminGetAdminUserRoles", "adminListAdminRoleAssignments",
  ]),
  ...from(() => import("../eventDetails.js"), [
    "adminGetEventDetails", "adminListEventDetails", "adminUpdateEventDetails",
  ]),
  ...from(() => import("../eventDirectory.js"), ["adminListEventDirectory"]),
  ...from(() => import("../eventIntakeDashboard.js"), [
    "adminGetEventIntakeDashboard",
  ]),
  ...from(() => import("../eventMessagingBudgetReview.js"), [
    "adminReviewEventMessagingBudget",
  ]),
  ...from(() => import("../externalEventDetails.js"), [
    "adminListExternalEventDetails",
  ]),
  ...from(() => import("../externalEventTakedown.js"), [
    "adminTakedownExternalEvent",
  ]),
  ...from(() => import("../inbox/callables.js"), [
    "adminGetInboxItem", "adminListInboxItems", "adminUpdateInboxItem",
  ]),
  ...from(() =>
    import("../inbox/myNominations.js"), ["adminListMyNominations"]),
  ...from(() => import("../listingEventImports.js"), [
    "adminGetListingEventReview", "adminPublishListingEvents",
  ]),
  ...from(() => import("../listingProgram/settings.js"), [
    "adminManageListingProgram",
  ]),
  ...from(() => import("../marketingOps.js"), [
    "adminCreateMarketingContentDraft", "adminGetMarketingOpsDashboard",
    "adminRecordMarketingReviewDecision",
  ]),
  ...from(() => import("../organizerClaimRecommendation.js"), [
    "adminRecommendOrganizerClaim",
  ]),
  ...from(() => import("../organizerClaimReview.js"), [
    "adminGetOrganizerClaimRequestDetails",
  ]),
  ...from(() => import("../organizerDetails.js"), [
    "adminGetOrganizerDetails", "adminListOrganizerDetails",
    "adminUpdateOrganizerDetails",
  ]),
  ...from(() => import("../organizerDirectory.js"), [
    "adminListOrganizerDirectory",
  ]),
  ...from(() => import("../organizerEntitlements.js"), [
    "adminGrantOrganizerEntitlement", "adminRevokeOrganizerEntitlementGrant",
  ]),
  ...from(() => import("../organizerIndexing.js"), [
    "adminSetOrganizerIndexStatus",
  ]),
  ...from(() => import("../organizerListingApproval.js"), [
    "adminApproveOrganizerListing",
  ]),
  ...from(() => import("../organizerListingReviewQueue.js"), [
    "adminGetOrganizerListingReview",
  ]),
  ...from(() =>
    import("../organizerOverview.js"), ["adminGetOrganizerOverview"]),
  ...from(() => import("../organizerPolicyGap.js"), [
    "adminDecideOrganizerPolicyGap",
  ]),
  ...from(() => import("../overview.js"), ["adminGetOverview"]),
  ...from(() => import("../peopleSearch.js"), ["adminSearchPeople"]),
  ...from(() => import("../safetyTriage.js"), [
    "adminAssignSafetyTriageItem", "adminGetSafetyTriageDetails",
  ]),
  ...from(() => import("../sales/callables.js"), [
    "adminAcceptSalesQuote", "adminApplySalesImport",
    "adminApplySalesImportCompensation", "adminApplySalesImportHistory",
    "adminGetSalesCommercialDetail", "adminLinkSalesInboundIntent",
    "adminListSalesCommercialReport", "adminListSalesImportHistory",
    "adminListSalesImportHistoryRows", "adminListSalesImportHosts",
    "adminListSalesImports", "adminListSalesInboundIntents",
    "adminPreviewSalesImport", "adminPreviewSalesImportCompensation",
    "adminPreviewSalesImportHistory", "adminReviseSalesQuote",
    "adminSetSalesAccountSuppression", "adminSetSalesContactability",
    "adminUpsertSalesPilotPlan",
  ]),
  ...from(() => import("../salesFitQueue/callables.js"), [
    "adminListSalesFitQueue", "adminRefreshSalesFitQueue",
    "adminRefreshSalesFitQueueBatch",
  ]),
  ...from(() => import("../salesIntelligence/callables.js"), [
    "adminGetSalesIntelligenceScore", "adminSaveSalesFactorAssessment",
    "adminSaveSalesScoreSnapshot",
  ]),
  ...from(() => import("../salesPrivacy/callables.js"), [
    "adminGetSalesPrivacyCase", "adminPreviewSalesPrivacyPlan",
  ]),
  ...from(() => import("../salesReporting/callables.js"), [
    "adminGetSalesFunnelReport",
  ]),
  ...from(() => import("../supplyIntakePolicies.js"), [
    "adminListSupplyIntakePolicies",
  ]),
  ...from(() => import("../../analytics/hostAnalytics.js"), [
    "adminGetHostAnalytics",
  ]),
  ...from(() => import("../../analytics/userAnalytics.js"), [
    "adminGetUserAnalytics",
  ]),
  ...from(() => import("../../catchMessaging/whatsappReplyHandlers.js"), [
    "adminSendCatchWhatsappReply",
  ]),
  ...from(() => import("../../cityInterest/adminGetCityInterest.js"), [
    "adminGetCityInterest",
  ]),
  ...from(() => import("../../commands/agentDoor/staffCallables.js"), [
    "adminListAgentApps",
  ]),
  ...from(() => import("../../commercialTerms/adminListCommercialTerms.js"), [
    "adminListCommercialTerms",
  ]),
  ...from(() => import("../../commercialTerms/manageCommercialTerms.js"), [
    "manageCommercialTerms",
  ]),
  ...from(() => import("../../discovery/discoverySettings.js"), [
    "adminGetDiscoverySettings", "adminUpdateDiscoverySettings",
  ]),
  ...from(() =>
    import("../../foundingHosts/adminManageFoundingHostOffers.js"), [
    "adminManageFoundingHostOffers",
  ]),
  ...from(() => import("../../growth/adminGetGrowth.js"), ["adminGetGrowth"]),
  ...from(() => import("../../marketplace/adminGetMarketplace.js"), [
    "adminGetMarketplace",
  ]),
  ...from(() =>
    import("../../money/financeMonth.js"), ["adminGetFinanceMonth"]),
  ...from(() => import("../../money/moneyLedgerExport.js"), [
    "adminExportMoneyLedger",
  ]),
  ...from(() => import("../../money/moneySettings.js"), [
    "adminManageMoneySettings",
  ]),
  ...from(() => import("../../money/nominatorCredits.js"), [
    "adminManageNominatorCredits",
  ]),
  ...from(() => import("../../money/organizerBills.js"), [
    "adminManageOrganizerBills",
  ]),
  ...from(() => import("../../money/paymentIssues.js"), [
    "adminManagePaymentIssues",
  ]),
  ...from(() => import("../../money/platformCosts.js"), [
    "adminManagePlatformCosts",
  ]),
  ...from(() => import("../../operations/supplyIntake/nominations.js"), [
    "adminNominateOrganizer",
  ]),
  ...from(() =>
    import("../../operations/supplyIntake/organizerEventRefresh.js"), [
    "adminRefreshOrganizerEvents",
  ]),
  ...from(() => import("../../organizers/organizerClaims.js"), [
    "adminDecideOrganizerClaim",
  ]),
  ...from(() => import("../../partners/callables.js"), [
    "adminAssignSalesPartner", "adminGetSalesPartnerAccess",
    "adminRevokeSalesPartnerAccess",
  ]),
  ...from(() => import("../../payments/managePaymentRoutingPolicy.js"), [
    "managePaymentRoutingPolicy",
  ]),
  ...from(() => import("../../safety/accountActions.js"), [
    "adminListAccountSafetyActions",
  ]),
  ...from(() => import("../../safety/safetySettings.js"), [
    "adminGetSafetySettings",
  ]),
  ...from(() => import("../../salesAssistant/connectionCallables.js"), [
    "adminListAssistantConnections",
  ]),
  ...from(() => import("../../salesDemo/callables.js"), [
    "adminGetSalesDemoInvitation", "adminGetSalesDemoPartnerReview",
    "adminIssueSalesDemoInvitation", "adminListSalesDemoBlueprints",
    "adminListSalesDemoInvitations", "adminRevokeSalesDemoInvitation",
    "adminShareSalesDemoPartnerReview", "adminWithdrawSalesDemoBlueprint",
  ]),
  ...from(() => import("../../supportInbox/adminSupport.js"), [
    "adminGetSupportConversation", "adminListSupportConversations",
    "adminListSupportSavedReplies", "adminRecordSupportMessage",
    "adminUpdateSupportConversation", "adminUpsertSupportSavedReply",
  ]),
  ...from(() => import("../../takedownRequests/admin.js"), [
    "adminGetTakedownRequest", "adminUpdateTakedownRequest",
  ]),
  ...from(() => import("../../walkthroughs/adminCallables.js"), [
    "adminListWalkthroughBookings", "adminSetWalkthroughAvailability",
    "adminUpdateWalkthroughBooking",
  ]),
};
