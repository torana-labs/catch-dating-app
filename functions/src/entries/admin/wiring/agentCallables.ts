import {type AdminCallables, from} from "../../../surfaces/admin/agentDoor/callables";

// The callable behind each staff agent tool, by name. The tool list is
// generated from the admin action catalog (platform/generated/
// adminActionCatalog.ts); door.test.ts fails when a tool has no callable
// here. Each module loads on its first call, so a cold start doesn't load
// all of Admin.

export const ADMIN_AGENT_CALLABLES: AdminCallables = {
  ...from(() => import("../../../surfaces/admin/accessApplications.js"), [
    "adminDecideAccessApplication", "adminGetAccessApplicationDetails",
  ]),
  ...from(() => import("../../../surfaces/admin/adminActionExecutions.js"), [
    "adminListActionExecutions",
  ]),
  ...from(() => import("../../../surfaces/admin/adminUserRoles.js"), [
    "adminGetAdminUserRoles", "adminListAdminRoleAssignments",
  ]),
  ...from(() => import("../../../surfaces/admin/eventDetails.js"), [
    "adminGetEventDetails", "adminListEventDetails", "adminUpdateEventDetails",
  ]),
  ...from(() => import("../../../surfaces/admin/eventDirectory.js"), ["adminListEventDirectory"]),
  ...from(() => import("../../../surfaces/admin/eventIntakeDashboard.js"), [
    "adminGetEventIntakeDashboard",
  ]),
  ...from(() => import("../../../surfaces/admin/eventMessagingBudgetReview.js"), [
    "adminReviewEventMessagingBudget",
  ]),
  ...from(() => import("../../../surfaces/admin/externalEventDetails.js"), [
    "adminListExternalEventDetails",
  ]),
  ...from(() => import("../../../surfaces/admin/externalEventTakedown.js"), [
    "adminTakedownExternalEvent",
  ]),
  ...from(() => import("../../../surfaces/admin/inbox/callables.js"), [
    "adminGetInboxItem", "adminListInboxItems", "adminUpdateInboxItem",
  ]),
  ...from(() =>
    import("../../../surfaces/admin/inbox/myNominations.js"), ["adminListMyNominations"]),
  ...from(() => import("../../../surfaces/admin/listingEventImports.js"), [
    "adminGetListingEventReview", "adminPublishListingEvents",
  ]),
  ...from(() => import("../../../surfaces/admin/listingProgram/settings.js"), [
    "adminManageListingProgram",
  ]),
  ...from(() => import("../../../surfaces/admin/marketingOps.js"), [
    "adminCreateMarketingContentDraft", "adminGetMarketingOpsDashboard",
    "adminRecordMarketingReviewDecision",
  ]),
  ...from(() => import("../../../surfaces/admin/organizerClaimRecommendation.js"), [
    "adminRecommendOrganizerClaim",
  ]),
  ...from(() => import("../../../surfaces/admin/organizerClaimReview.js"), [
    "adminGetOrganizerClaimRequestDetails",
  ]),
  ...from(() =>
    import("../../../surfaces/admin/customDomains/manageCustomDomains.js"), [
    "adminManageCustomDomains",
  ]),
  ...from(() => import("../../../surfaces/admin/organizerDetails.js"), [
    "adminGetOrganizerDetails", "adminListOrganizerDetails",
    "adminUpdateOrganizerDetails",
  ]),
  ...from(() => import("../../../surfaces/admin/organizerDirectory.js"), [
    "adminListOrganizerDirectory",
  ]),
  ...from(() => import("../../../surfaces/admin/organizerEntitlements.js"), [
    "adminGrantOrganizerEntitlement", "adminRevokeOrganizerEntitlementGrant",
  ]),
  ...from(() => import("../../../surfaces/admin/organizerIndexing.js"), [
    "adminSetOrganizerIndexStatus",
  ]),
  ...from(() => import("../../../surfaces/admin/organizerListingApproval.js"), [
    "adminApproveOrganizerListing",
  ]),
  ...from(() => import("../../../surfaces/admin/organizerListingReviewQueue.js"), [
    "adminGetOrganizerListingReview",
  ]),
  ...from(() =>
    import("../../../surfaces/admin/organizerOverview.js"), ["adminGetOrganizerOverview"]),
  ...from(() => import("../../../surfaces/admin/organizerPolicyGap.js"), [
    "adminDecideOrganizerPolicyGap",
  ]),
  ...from(() => import("../../../surfaces/admin/overview.js"), ["adminGetOverview"]),
  ...from(() => import("../../../surfaces/admin/peopleSearch.js"), ["adminSearchPeople"]),
  ...from(() => import("../../../surfaces/admin/safetyTriage.js"), [
    "adminAssignSafetyTriageItem", "adminGetSafetyTriageDetails",
  ]),
  ...from(() => import("../../../domain/sales/callables.js"), [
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
  ...from(() => import("../../../domain/sales/salesFitQueue/callables.js"), [
    "adminListSalesFitQueue", "adminRefreshSalesFitQueue",
    "adminRefreshSalesFitQueueBatch",
  ]),
  ...from(() => import("../../../domain/sales/salesIntelligence/callables.js"), [
    "adminGetSalesIntelligenceScore", "adminSaveSalesFactorAssessment",
    "adminSaveSalesScoreSnapshot",
  ]),
  ...from(() => import("../../../domain/sales/salesPrivacy/callables.js"), [
    "adminGetSalesPrivacyCase", "adminPreviewSalesPrivacyPlan",
  ]),
  ...from(() => import("../../../domain/sales/salesReporting/callables.js"), [
    "adminGetSalesFunnelReport",
  ]),
  ...from(() => import("../../../surfaces/admin/supplyIntakePolicies.js"), [
    "adminListSupplyIntakePolicies",
  ]),
  ...from(() => import("../../../domain/insights/analytics/hostAnalytics.js"), [
    "adminGetHostAnalytics",
  ]),
  ...from(() => import("../../../domain/insights/analytics/userAnalytics.js"), [
    "adminGetUserAnalytics",
  ]),
  ...from(() => import("../../../domain/messaging/catchMessaging/whatsappReplyHandlers.js"), [
    "adminSendCatchWhatsappReply",
  ]),
  ...from(() => import("../../../domain/sales/cityInterest/adminGetCityInterest.js"), [
    "adminGetCityInterest",
  ]),
  ...from(() => import("../../../domain/sales/notifySignups/adminNotifySignups.js"), [
    "adminListNotifySignups",
  ]),
  ...from(() => import("../../../surfaces/admin/hostSources/adminGetHostSources.js"), [
    "adminGetHostSources",
  ]),
  ...from(() => import("../../../surfaces/admin/stoppedDrafts/adminListStoppedDrafts.js"), [
    "adminListStoppedDrafts",
  ]),
  ...from(() => import("../../../surfaces/admin/testRecords/callables.js"), [
    "adminListTestRecords",
  ]),
  ...from(() => import("../../../surfaces/admin/askOutmoreQuestions.js"), [
    "adminListAskOutmoreQuestions",
  ]),
  ...from(() => import("../../../surfaces/admin/agentDoor/staffCallables.js"), [
    "adminListAgentApps", "adminListAgentFeatureRequests",
  ]),
  ...from(() => import("../../../surfaces/admin/commercialTerms/adminListCommercialTerms.js"), [
    "adminListCommercialTerms",
  ]),
  ...from(() => import("../../../domain/payments/commercialTerms/manageCommercialTerms.js"), [
    "manageCommercialTerms",
  ]),
  ...from(() => import("../../../domain/discovery/discoverySettings.js"), [
    "adminGetDiscoverySettings", "adminUpdateDiscoverySettings",
  ]),
  ...from(() =>
    import("../../../domain/payments/foundingHosts/adminManageFoundingHostOffers.js"), [
    "adminManageFoundingHostOffers",
  ]),
  ...from(() => import("../../../surfaces/admin/growth/adminGetGrowth.js"), ["adminGetGrowth"]),
  ...from(() => import("../../../domain/insights/marketplace/adminGetMarketplace.js"), [
    "adminGetMarketplace",
  ]),
  ...from(() =>
    import("../../../domain/payments/money/financeMonth.js"), ["adminGetFinanceMonth"]),
  ...from(() => import("../../../domain/payments/money/moneyLedgerExport.js"), [
    "adminExportMoneyLedger",
  ]),
  ...from(() => import("../../../domain/payments/money/moneySettings.js"), [
    "adminManageMoneySettings",
  ]),
  ...from(() => import("../../../domain/payments/money/nominatorCredits.js"), [
    "adminManageNominatorCredits",
  ]),
  ...from(() => import("../../../domain/payments/money/organizerBills.js"), [
    "adminManageOrganizerBills",
  ]),
  ...from(() => import("../../../surfaces/admin/money/paymentIssues.js"), [
    "adminManagePaymentIssues",
  ]),
  ...from(() => import("../../../domain/payments/money/platformCosts.js"), [
    "adminManagePlatformCosts",
  ]),
  ...from(() => import("../../../domain/supply/supplyIntake/nominations.js"), [
    "adminNominateOrganizer",
  ]),
  ...from(() =>
    import("../../../domain/supply/supplyIntake/organizerEventRefresh.js"), [
    "adminRefreshOrganizerEvents",
  ]),
  ...from(() => import("../../organizers/wiring/claims.js"), [
    "adminDecideOrganizerClaim",
  ]),
  ...from(() => import("../../../domain/sales/partners/callables.js"), [
    "adminApproveSalesPartnerMarketing", "adminAssignSalesPartner",
    "adminGetSalesPartnerAccess", "adminPreviewSalesPartnerMarketing",
    "adminRevokeSalesPartnerAccess", "adminRevokeSalesPartnerMarketing",
  ]),
  ...from(() => import("../../../domain/payments/managePaymentRoutingPolicy.js"), [
    "managePaymentRoutingPolicy",
  ]),
  ...from(() => import("../../safety/wiring/accountActions.js"), [
    "adminListAccountSafetyActions",
  ]),
  ...from(() => import("../../../domain/messaging/messagingStops.js"), [
    "adminGetMessagingStops",
  ]),
  ...from(() => import("../../../domain/safety/safetySettings.js"), [
    "adminGetSafetySettings",
  ]),
  ...from(() => import("../../../surfaces/admin/salesAssistant/connectionCallables.js"), [
    "adminListAssistantConnections",
  ]),
  ...from(() => import("../../../domain/sales/salesDemo/callables.js"), [
    "adminGetSalesDemoInvitation", "adminGetSalesDemoPartnerReview",
    "adminIssueSalesDemoInvitation", "adminListSalesDemoBlueprints",
    "adminListSalesDemoInvitations", "adminRevokeSalesDemoInvitation",
    "adminShareSalesDemoPartnerReview", "adminWithdrawSalesDemoBlueprint",
  ]),
  ...from(() => import("../../../domain/messaging/supportInbox/adminSupport.js"), [
    "adminGetSupportConversation", "adminListSupportConversations",
    "adminListSupportSavedReplies", "adminRecordSupportMessage",
    "adminUpdateSupportConversation", "adminUpsertSupportSavedReply",
  ]),
  ...from(() => import("../../../surfaces/admin/takedownRequests/admin.js"), [
    "adminGetTakedownRequest", "adminUpdateTakedownRequest",
  ]),
  ...from(() => import("../../../domain/sales/walkthroughs/adminCallables.js"), [
    "adminListWalkthroughBookings", "adminSetWalkthroughAvailability",
    "adminUpdateWalkthroughBooking",
  ]),
};
