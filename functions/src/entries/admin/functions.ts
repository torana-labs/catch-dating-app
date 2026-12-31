// The Functions this area deploys. src/index.ts re-exports this file
// (read by functions/scripts/functionExports.cjs).

export {
  adminGetAdminUserRoles,
  adminListAdminRoleAssignments,
  adminSetAdminUserRoles,
} from "../../surfaces/admin/adminUserRoles";
export {adminGetOverview} from "../../surfaces/admin/overview";
export {
  adminAssignSafetyTriageItem,
  adminDecideSafetyTriageItem,
  adminGetSafetyTriageDetails,
} from "../../surfaces/admin/safetyTriage";
export {
  adminDecideAccessApplication,
  adminGetAccessApplicationDetails,
} from "../../surfaces/admin/accessApplications";
export {
  adminGetOrganizerClaimRequestDetails,
} from "../../surfaces/admin/organizerClaimReview";
export {
  adminSetOrganizerIndexStatus,
} from "../../surfaces/admin/organizerIndexing";
export {
  adminGetOrganizerDetails,
  adminListOrganizerDetails,
  adminUpdateOrganizerDetails,
} from "../../surfaces/admin/organizerDetails";
export {
  adminGetEventDetails,
  adminListEventDetails,
  adminUpdateEventDetails,
} from "../../surfaces/admin/eventDetails";
export {
  adminListExternalEventDetails,
} from "../../surfaces/admin/externalEventDetails";
export {
  adminListOrganizerDirectory,
} from "../../surfaces/admin/organizerDirectory";
export {
  adminListEventDirectory,
} from "../../surfaces/admin/eventDirectory";
export {
  adminGetOrganizerOverview,
} from "../../surfaces/admin/organizerOverview";
export {
  adminTakedownExternalEvent,
} from "../../surfaces/admin/externalEventTakedown";
export {
  adminGetEventIntakeDashboard,
} from "../../surfaces/admin/eventIntakeDashboard";
export {
  adminListActionExecutions,
  adminRecordActionExecution,
} from "../../surfaces/admin/adminActionExecutions";
export {
  adminApproveOrganizerListing,
} from "../../surfaces/admin/organizerListingApproval";
export {
  adminGetOrganizerListingReview,
} from "../../surfaces/admin/organizerListingReviewQueue";
export {
  adminGetInboxItem,
  adminListInboxItems,
  adminUpdateInboxItem,
} from "../../surfaces/admin/inbox/callables";
export {adminListMyNominations} from "../../surfaces/admin/inbox/myNominations";
export {
  onAccessApplicationWrittenSyncInbox,
  onExternalEventWrittenSyncInbox,
  onOrganizerClaimRequestWrittenSyncInbox,
  onSalesInboundIntentWrittenSyncInbox,
  onSupplyIntakeRequestWrittenSyncInbox,
  onTakedownRequestWrittenSyncInbox,
  onWalkthroughBookingWrittenSyncInbox,
  reconcileAdminInboxNightly,
  wakeSnoozedInboxItemsEvery30Minutes,
} from "../../surfaces/admin/inbox/triggers";
export {
  adminRecommendOrganizerClaim,
} from "../../surfaces/admin/organizerClaimRecommendation";
export {adminSearchPeople} from "../../surfaces/admin/peopleSearch";
export {
  adminGetListingEventReview,
  adminPublishListingEvents,
} from "../../surfaces/admin/listingEventImports";
export {
  adminListSupplyIntakePolicies,
} from "../../surfaces/admin/supplyIntakePolicies";
export {adminAiFallbackTestCall} from "../../surfaces/admin/aiFallbackTestCall";
export {
  adminManageListingProgram,
} from "../../surfaces/admin/listingProgram/settings";
export {
  adminDecideOrganizerPolicyGap,
} from "../../surfaces/admin/organizerPolicyGap";
export {
  adminDecideEventMessagingBudget,
} from "../../surfaces/admin/eventMessagingBudget";
export {
  adminReviewEventMessagingBudget,
} from "../../surfaces/admin/eventMessagingBudgetReview";
export {
  adminApplyEventMessagingBudget,
} from "../../surfaces/admin/eventMessagingBudgetApplication";
export {
  adminGrantOrganizerEntitlement,
  adminRevokeOrganizerEntitlementGrant,
} from "../../surfaces/admin/organizerEntitlements";
export {
  adminCreateMarketingContentDraft,
  adminGetMarketingOpsDashboard,
  adminRecordMarketingReviewDecision,
} from "../../surfaces/admin/marketingOps";
export {
  adminListSalesAccounts,
  adminGetSalesAccount,
  adminListSalesTasks,
  adminListSalesOpportunities,
  adminListSalesCustomFields,
  adminListSalesImports,
  adminListSalesImportHosts,
  adminGetSalesReceipt,
  adminListSalesInboundIntents,
  adminPreviewSalesImport, adminPreviewSalesImportCompensation,
  adminApplySalesImportCompensation,
  adminListSalesContacts,
  adminListSalesEvidence,
  adminCreateSalesAccount,
  adminUpdateSalesAccount,
  adminUpsertSalesTask,
  adminUpsertSalesOpportunity,
  adminRecordSalesActivity,
  adminCreateSalesCustomField,
  adminSetSalesCustomFieldValue,
  adminLinkSalesInboundIntent,
  adminApplySalesImport,
  adminUpsertSalesContact,
  adminAddSalesEvidence,
  adminSetSalesAccountSuppression,
  adminSettleSalesDuplicate,
  adminSetSalesContactability,
  adminProposeSalesEvidence,
  adminReviewSalesEvidenceProposal,
  adminListSalesEvidenceProposals,
  adminGetSalesCommercialDetail,
  adminListSalesCommercialReport,
  adminUpsertSalesPilotPlan,
  adminReviseSalesQuote,
  adminApproveSalesQuote,
  adminAcceptSalesQuote,
  adminAttestSalesHostSettlement,
} from "../../domain/sales/callables";
export {
  adminNextSalesOutreach,
  adminConfirmSalesOutreach,
  adminSaveSalesOutreachPolicy,
  adminSaveSalesOutreachTemplates,
  adminSaveSalesQualificationPolicy,
  adminGetSalesOutreachStatus,
} from "../../domain/sales/outreachCallables";
export {
  adminSaveSalesIntelligencePolicy,
  adminSaveSalesFactorAssessment,
  adminSaveSalesIntelligenceClause,
  adminReviewSalesIntelligenceClause,
  adminSaveSalesScoreSnapshot,
  adminReviewSalesOutreachDraft,
  adminCopySalesOutreachDraft,
  adminGetSalesIntelligenceScore,
  adminGetSalesIntelligenceCatalog,
  adminListSalesOutreachDrafts,
  adminBuildSalesOutreachInput,
  adminGenerateSalesOutreachDraft,
  adminGetSalesOutreachDraftJob,
  adminGetSalesOutreachDraft,
} from "../../domain/sales/salesIntelligence/callables";
export {
  adminListSalesOutreachProposals,
  adminReviewSalesOutreachProposal,
} from "../../surfaces/admin/salesOutreachProposals";
export {adminListSalesFitQueue, adminRefreshSalesFitQueue,
  adminRefreshSalesFitQueueBatch} from "../../domain/sales/salesFitQueue/callables";
export {adminPreviewSalesImportHistory, adminApplySalesImportHistory,
  adminListSalesImportHistory, adminListSalesImportHistoryRows} from
  "../../domain/sales/callables";
export {adminGetSalesFunnelReport} from "../../domain/sales/salesReporting/callables";
export {adminReviewSalesPrivacyPolicy, adminRestrictSalesOrganizer,
  adminPreviewSalesPrivacyPlan, adminReviewSalesPrivacyPlan,
  adminApplySalesPrivacyBatch, adminGetSalesPrivacyCase} from
  "../../domain/sales/salesPrivacy/callables";
export {adminListAssistantActivity} from "../../surfaces/admin/agentDoor/requestCallables";
export {
  adminDecideAssistantRequest, adminListAssistantRequests,
} from "./wiring/assistantRequests";
export {adminGetHostSources} from
  "../../surfaces/admin/hostSources/adminGetHostSources";
export {adminListStoppedDrafts} from
  "../../surfaces/admin/stoppedDrafts/adminListStoppedDrafts";
export {
  adminListTestRecords,
  adminMarkTestRecord,
} from "../../surfaces/admin/testRecords/callables";
