import {loadOverview} from "../../../shared/api/adminApi";
import {listAssistantRequests, type AssistantRequest} from "../../../shared/api/assistantRequestsApi";
import type {AdminOverviewResponse} from "../../../shared/types/adminTypes";

/** Today's overview snapshot: every queue waiting on a person, and source freshness. */
export function loadNowSnapshot(): Promise<AdminOverviewResponse> {
  return loadOverview();
}

/** What the signed-in person's own assistants ask them to approve. */
export function loadNowRequests(): Promise<AssistantRequest[]> {
  return listAssistantRequests();
}
