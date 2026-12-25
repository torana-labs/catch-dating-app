import {
  OperationActionReceipt,
  OperationLease,
  OperationRun,
  OperationWorkItem,
  WorkItemLifecycleStatus,
  WorkItemPrimaryStage,
} from "./models";

export interface ListPage<T> {
  items: T[];
  nextCursor: string | null;
}

export interface RunListQuery {
  workflowId?: string;
  status?: OperationRun["status"];
  limit: number;
  cursor?: string | null;
}

export interface WorkItemListQuery {
  workflowId?: string;
  runId?: string;
  primaryStage?: WorkItemPrimaryStage;
  entityKind?: string;
  lifecycleStatus?: WorkItemLifecycleStatus;
  humanReviewRequired?: boolean;
  limit: number;
  cursor?: string | null;
}

export interface AdminWorkItemListQuery extends WorkItemListQuery {
  allowedPrimaryStages: readonly WorkItemPrimaryStage[];
}

export interface UnavailableWorkItem {
  documentId: string;
  reason: "invalid_record" | "document_id_mismatch" | "scope_mismatch" |
    "unsupported_stage";
  issues: Array<{path: string; code: string}>;
  issuesTruncated: boolean;
}

export interface AdminWorkItemPage extends ListPage<OperationWorkItem> {
  scannedCount: number;
  unavailableRecords: UnavailableWorkItem[];
}

/** Read-only projection; unavailable records never become worker inputs. */
export interface OperationWorkItemAdminReadRepository {
  listWorkItemsForAdmin(query: AdminWorkItemListQuery):
    Promise<AdminWorkItemPage>;
}

export interface ActionReceiptListQuery {
  runId?: string;
  workItemId?: string;
  limit: number;
  cursor?: string | null;
}

export interface OperationRunRepository {
  createRun(run: OperationRun): Promise<OperationRun>;
  getRun(runId: string): Promise<OperationRun | null>;
  saveRun(run: OperationRun, expectedRevision: number):
    Promise<OperationRun>;
  listRuns(query: RunListQuery): Promise<ListPage<OperationRun>>;
}

export interface OperationWorkItemRepository {
  createWorkItem(workItem: OperationWorkItem): Promise<OperationWorkItem>;
  getWorkItem(workItemId: string): Promise<OperationWorkItem | null>;
  saveWorkItem(workItem: OperationWorkItem, expectedRevision: number):
    Promise<OperationWorkItem>;
  listWorkItems(query: WorkItemListQuery):
    Promise<ListPage<OperationWorkItem>>;
}

export interface OperationActionReceiptRepository {
  appendActionReceipt(receipt: OperationActionReceipt):
    Promise<OperationActionReceipt>;
  getActionReceipt(actionId: string): Promise<OperationActionReceipt | null>;
  findActionReceiptByIdempotencyKey(
    runId: string,
    workItemId: string,
    idempotencyKey: string
  ): Promise<OperationActionReceipt | null>;
  listActionReceipts(query: ActionReceiptListQuery):
    Promise<ListPage<OperationActionReceipt>>;
}

export interface AcquireLeaseInput {
  leaseId: string;
  resourceType: OperationLease["resourceType"];
  resourceId: string;
  ownerId: string;
  idempotencyKey: string;
  acquiredAt: string;
  expiresAt: string;
}

export interface HeartbeatLeaseInput {
  leaseId: string;
  ownerId: string;
  fencingToken: number;
  heartbeatAt: string;
  expiresAt: string;
}

export interface ReleaseLeaseInput {
  leaseId: string;
  ownerId: string;
  fencingToken: number;
  releasedAt: string;
}

export interface OperationLeaseRepository {
  acquireLease(input: AcquireLeaseInput): Promise<OperationLease>;
  heartbeatLease(input: HeartbeatLeaseInput): Promise<OperationLease>;
  releaseLease(input: ReleaseLeaseInput): Promise<OperationLease>;
  getLease(leaseId: string): Promise<OperationLease | null>;
}
