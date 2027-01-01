import {loadAdminCallableValidators} from "../../../generated/validators/adminCallableValidators";
import type {AdminListTestRecordsCallablePayload} from "../../../generated/contracts/adminListTestRecordsCallablePayload";
import type {AdminListTestRecordsCallableResponse} from "../../../generated/contracts/adminListTestRecordsCallableResponse";
import type {AdminMarkTestRecordCallablePayload} from "../../../generated/contracts/adminMarkTestRecordCallablePayload";
import type {AdminMarkTestRecordCallableResponse} from "../../../generated/contracts/adminMarkTestRecordCallableResponse";
import {dataMode} from "../../../shared/api/dataMode";
import {functions} from "../../../shared/api/firebaseFunctions";
import {httpsCallable} from "../../../shared/api/httpsCallable";

export type TestRecords = AdminListTestRecordsCallableResponse;
export type TestRecordKind = AdminMarkTestRecordCallablePayload["kind"];
export type TestRecordChange = AdminMarkTestRecordCallablePayload;

/** What is marked as a test, and what looks like one. */
export async function loadTestRecords(): Promise<TestRecords> {
  const payload: AdminListTestRecordsCallablePayload = {};
  if (dataMode() === "sample") return sampleTestRecords();
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators("adminListTestRecords");
  validateAdminCallableRequest("adminListTestRecords", payload);
  const response = await httpsCallable<AdminListTestRecordsCallablePayload, TestRecords>(functions, "adminListTestRecords")(payload);
  validateAdminCallableResponse("adminListTestRecords", response.data);
  return response.data;
}

/** Marks or unmarks one record. */
export async function markTestRecord(payload: TestRecordChange): Promise<AdminMarkTestRecordCallableResponse> {
  if (dataMode() === "sample") throw new Error("Sample data can’t be marked.");
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators("adminMarkTestRecord");
  validateAdminCallableRequest("adminMarkTestRecord", payload);
  const response = await httpsCallable<AdminMarkTestRecordCallablePayload, AdminMarkTestRecordCallableResponse>(functions, "adminMarkTestRecord")(payload);
  validateAdminCallableResponse("adminMarkTestRecord", response.data);
  return response.data;
}

// Sample mode. Synthetic records and a reserved number.
export function sampleTestRecords(): TestRecords {
  return {generatedAt: "2026-12-31T09:00:00.000Z",
    marked: [
      {recordId: "a".repeat(64), kind: "phone", value: "+919000000099", label: "+919000000099", note: "Practice phone", markedAt: "2026-12-30T09:00:00.000Z"},
      {recordId: "b".repeat(64), kind: "organizer", value: "sample-payments-test", label: "Payments TEST fixture", note: null, markedAt: "2026-12-29T09:00:00.000Z"},
    ],
    suggested: [
      {kind: "organizer", value: "sample-lantern", label: "Lantern Lane Social", reason: "test_event"},
      {kind: "inboxItem", value: "enquiry-sample-qa", label: "Synthetic QA, do not contact", reason: "named_as_test"},
      {kind: "inboxItem", value: "enquiry-sample-address", label: "Asha Rao", reason: "test_address"},
    ]};
}
