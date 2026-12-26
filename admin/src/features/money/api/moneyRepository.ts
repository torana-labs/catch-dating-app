import {httpsCallable} from "../../../shared/api/httpsCallable";
import {loadAdminCallableValidators} from
  "../../../generated/validators/adminCallableValidators";
import type {AdminManageOrganizerBillsCallablePayload} from
  "../../../generated/contracts/adminManageOrganizerBillsCallablePayload";
import type {AdminManageOrganizerBillsCallableResponse} from
  "../../../generated/contracts/adminManageOrganizerBillsCallableResponse";
import type {AdminManagePaymentIssuesCallablePayload} from
  "../../../generated/contracts/adminManagePaymentIssuesCallablePayload";
import type {AdminManagePaymentIssuesCallableResponse} from
  "../../../generated/contracts/adminManagePaymentIssuesCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";
import {moneySampleNowMillis, sampleManageOrganizerBills,
  sampleManagePaymentIssues} from "../model/moneySamples";

export type BillsMonth = AdminManageOrganizerBillsCallableResponse;
export type Bill = BillsMonth["bills"][number];
export type BillAction = Exclude<AdminManageOrganizerBillsCallablePayload["action"],
  "list" | "generate" | OrganizerBillsAction>;
/** Holds or releases automatic sending for every bill of one organizer. */
export type OrganizerBillsAction = "holdOrganizer" | "releaseOrganizerHold";
export type IssuesView = AdminManagePaymentIssuesCallableResponse;
export type MoneyIssue = IssuesView["issues"][number];

/** Money's clock: the sample clock in sample mode, so overdue bills stay overdue. */
export function moneyNowMillis(): number {
  return dataMode() === "sample" ? moneySampleNowMillis : Date.now();
}

async function call<Request, Response>(name: string, payload: Request,
  sample: (payload: Request) => Response): Promise<Response> {
  if (dataMode() === "sample") {
    await new Promise((resolve) => window.setTimeout(resolve, 120));
    return sample(payload);
  }
  const {validateAdminCallableRequest, validateAdminCallableResponse} =
    await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, payload);
  const response = await httpsCallable<Request, Response>(functions,
    name)(payload);
  validateAdminCallableResponse(name, response.data);
  return response.data;
}

/** Reads one month's bills, or makes them from its bookings. */
export function loadBills(month: string | null, generate = false):
  Promise<BillsMonth> {
  return call<AdminManageOrganizerBillsCallablePayload, BillsMonth>(
    "adminManageOrganizerBills", {action: generate ? "generate" : "list",
      month, organizerId: null, billId: null, expectedRevision: null,
      note: null},
    sampleManageOrganizerBills);
}

/** Every bill of one organizer, newest month first, for its Money tab. */
export function loadOrganizerBills(organizerId: string): Promise<BillsMonth> {
  return call<AdminManageOrganizerBillsCallablePayload, BillsMonth>(
    "adminManageOrganizerBills", {action: "list", month: null, organizerId,
      billId: null, expectedRevision: null, note: null},
    sampleManageOrganizerBills);
}

/** Sends, reminds, marks paid or writes off one bill. */
export function actOnBill(bill: Pick<Bill, "billId" | "revision">,
  action: BillAction, note: string | null): Promise<BillsMonth> {
  return call<AdminManageOrganizerBillsCallablePayload, BillsMonth>(
    "adminManageOrganizerBills", {action, month: null, organizerId: null,
      billId: bill.billId,
      expectedRevision: bill.revision, note: note?.trim() || null},
    sampleManageOrganizerBills);
}

/** Holds or releases automatic sending for one organizer, then rereads its bills. */
export function actOnOrganizerBills(organizerId: string, action: OrganizerBillsAction,
  note: string | null): Promise<BillsMonth> {
  return call<AdminManageOrganizerBillsCallablePayload, BillsMonth>(
    "adminManageOrganizerBills", {action, month: null, organizerId, billId: null,
      expectedRevision: null, note: note?.trim() || null},
    sampleManageOrganizerBills);
}

/** Reads Money's open or resolved issues. */
export function loadIssues(view: IssuesView["view"]): Promise<IssuesView> {
  return call<AdminManagePaymentIssuesCallablePayload, IssuesView>(
    "adminManagePaymentIssues", {action: "list", view, issueId: null,
      note: null}, sampleManagePaymentIssues);
}

/** What staff can do about one open issue. */
export type IssueAction = Exclude<
  AdminManagePaymentIssuesCallablePayload["action"], "list">;

/** Confirms a booking, sends or records a refund, or closes an issue, then
 * rereads the open view. */
export function actOnIssue(issueId: string, action: IssueAction,
  note: string | null):
  Promise<IssuesView> {
  return call<AdminManagePaymentIssuesCallablePayload, IssuesView>(
    "adminManagePaymentIssues", {action, view: "open", issueId,
      note: note?.trim() || null}, sampleManagePaymentIssues);
}
