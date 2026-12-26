import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import {functions} from "../../../shared/api/firebaseFunctions";
import {dataMode} from "../../../shared/api/dataMode";
import type {SalesLifecycleStage} from "../model/salesTypes";
export interface SalesFunnelReport {
  schemaVersion: 1; asOf: string; since: string;
  coverage: "complete_bounded_snapshot";
  activeHosts: number; opportunities: number; hostsWithOpportunities: number;
  stages: Array<{stage: string; opportunities: number; distinctHosts: number;
    enteredInWindow: number; distinctHostsEntered: number}>;
  overdueOpportunities: number; hostsWithOverdueOpportunities: number;
  opportunitiesMissingNextStep: number; openObligations: number;
  overdueObligations: number; heldHosts: number; duplicateReviewHosts: number;
  excludedArchivedOrRestrictedHosts: number; movementEvents: number;
  revenueStatus: "not_calculated";
  /** Hosts at each lifecycle stage, from growth facts. Absent from older reports. */
  lifecycle?: Array<{stage: SalesLifecycleStage; hosts: number}>;
  /** Confirmed sends in the window and the replies that followed them. Absent from older reports. */
  outreach?: SalesOutreachReport;
}
export interface SalesOutreachGroup {key: string; sends: number; replied: number}
export type SalesCopySlot = "observation" | "capability" | "reference" | "cta";
export interface SalesOutreachReport {
  attribution: "reply_before_next_send";
  sends: number; replied: number; sendsWithoutDraft: number;
  byChannel: SalesOutreachGroup[];
  byRecipientType: SalesOutreachGroup[];
  byCopyFeature: Array<{slot: SalesCopySlot; templateId: string | null;
    templateText: string | null; sends: number; replied: number}>;
}
export async function getSalesFunnelReport(since: string): Promise<SalesFunnelReport> {
  if (dataMode() === "sample") throw new Error("Company reporting requires live Sales records.");
  const name = "adminGetSalesFunnelReport";
  const {validateAdminCallableRequest, validateAdminCallableResponse} =
    await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, {since});
  const result = await httpsCallable<{since: string}, SalesFunnelReport>(functions, name)({since});
  validateAdminCallableResponse(name, result.data);
  return result.data;
}
