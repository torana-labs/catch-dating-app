// The Functions this area deploys. src/index.ts re-exports this file
// (read by functions/scripts/functionExports.cjs).

export {
  getSalesDemoSetup, prepareSalesDemoFormDraft, getSalesDemoPreview,
  startSalesDemo,
  getSalesDemoSession,
  advanceSalesDemo,
  adminSaveSalesDemoBlueprint,
  adminReviewSalesDemoBlueprint,
  adminWithdrawSalesDemoBlueprint,
  adminIssueSalesDemoInvitation,
  adminRevokeSalesDemoInvitation,
  adminGetSalesDemoBlueprint,
  adminGetSalesDemoInvitation,
  adminGetSalesDemoCapability,
  adminListSalesDemoBlueprints,
  adminListSalesDemoInvitations,
  expireSalesDemos,
} from "../../domain/sales/salesDemo/callables";
export {createSalesDemoContinuation, getSalesDemoContinuation,
  prepareSalesDemoContinuationForm} from "../../domain/sales/salesDemo/callables";
export {adminGetSalesDemoPartnerReview,
  adminShareSalesDemoPartnerReview} from "../../domain/sales/salesDemo/callables";
export {openOutreachLink} from "../../domain/sales/salesDemo/outreachLinkHttp";
