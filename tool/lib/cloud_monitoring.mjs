// Read-only Cloud Monitoring helpers for the daily prod watches
// (app_check_watch.mjs, booking_check.mjs). They use gcloud's credentials:
// in CI prod's existing workload identity, whose Firebase Viewer role includes
// monitoring.timeSeries.list and apikeys.keys.list; locally the operator's own
// login. The access token only ever goes into a request header.
import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";

export const DAY_MS = 24 * 60 * 60 * 1000;

/** Prod's project id, from .firebaserc. */
export function prodProject() {
  return JSON.parse(fs.readFileSync(".firebaserc", "utf8")).projects.prod;
}

/** gcloud's current access token. */
export function accessToken() {
  const result = spawnSync("gcloud", ["auth", "print-access-token", "--quiet"],
    {encoding: "utf8", maxBuffer: 1024 * 1024, timeout: 120_000});
  assert.equal(result.status, 0, `gcloud auth print-access-token failed: ${(result.stderr ?? "").slice(0, 500)}`);
  return result.stdout.trim();
}

async function getJson(url, token) {
  const response = await fetch(url, {headers: {Authorization: `Bearer ${token}`}});
  const body = await response.json();
  assert.ok(response.ok, `${new URL(url).host} answered ${response.status}: ${body?.error?.message ?? ""}`);
  return body;
}

/**
 * Time series summed per alignment period (a day by default) across every
 * series that shares the groupBy labels.
 */
export async function timeSeries({project, token, filter, groupBy, start, end, periodSeconds = 86400}) {
  const series = [];
  let pageToken = "";
  do {
    const params = new URLSearchParams({
      filter, "interval.startTime": start.toISOString(), "interval.endTime": end.toISOString(),
      "aggregation.alignmentPeriod": `${periodSeconds}s`, "aggregation.perSeriesAligner": "ALIGN_SUM",
      "aggregation.crossSeriesReducer": "REDUCE_SUM",
    });
    for (const field of groupBy) params.append("aggregation.groupByFields", field);
    if (pageToken) params.set("pageToken", pageToken);
    const body = await getJson(`https://monitoring.googleapis.com/v3/projects/${project}/timeSeries?${params}`, token);
    series.push(...(body.timeSeries ?? []));
    pageToken = body.nextPageToken ?? "";
  } while (pageToken);
  return series;
}

/** The project's API keys as {uid, displayName}: names only, never key strings. */
export async function apiKeys({project, token}) {
  const keys = [];
  let pageToken = "";
  do {
    const params = new URLSearchParams({pageSize: "100"});
    if (pageToken) params.set("pageToken", pageToken);
    const body = await getJson(`https://apikeys.googleapis.com/v2/projects/${project}/locations/global/keys?${params}`, token);
    keys.push(...(body.keys ?? []).map((key) => ({uid: key.uid, displayName: key.displayName ?? ""})));
    pageToken = body.nextPageToken ?? "";
  } while (pageToken);
  return keys;
}

/** A time series point's value as a number. */
export function pointValue(point) {
  return Number(point.value?.int64Value ?? point.value?.doubleValue ?? 0);
}
