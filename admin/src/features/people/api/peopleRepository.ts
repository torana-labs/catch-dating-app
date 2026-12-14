import {loadUserAnalytics, searchPeople} from "../../../shared/api/adminApi";
import type {AdminSearchPeopleCallableResponse} from
  "../../../generated/contracts/adminSearchPeopleCallableResponse";
import type {
  UserAnalyticsQueryPayload,
  UserAnalyticsResponse,
} from "../../../shared/types/adminTypes";

export type PeopleSearchResult = AdminSearchPeopleCallableResponse;
export type PersonRow = PeopleSearchResult["rows"][number];
export type PersonActivityQuery = UserAnalyticsQueryPayload;
export type PersonActivityReport = UserAnalyticsResponse;

/** Search by name, phone or user id. The server logs every search. */
export function findPeople(query: string): Promise<PeopleSearchResult> {
  return searchPeople({query, limit: 25});
}

/**
 * One person's activity over a range: adminGetUserAnalytics, which only an
 * owner may call and which the server logs.
 */
export function loadPersonActivity(
  query: PersonActivityQuery
): Promise<PersonActivityReport> {
  return loadUserAnalytics(query);
}
