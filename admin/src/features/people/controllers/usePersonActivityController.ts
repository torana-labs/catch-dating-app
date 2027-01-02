import {useQuery} from "@tanstack/react-query";
import {useCallback, useMemo, useState} from "react";
import {adminQueryKeys} from "../../../shared/query/queryKeys";
import type {
  UserAnalyticsGranularity,
  UserAnalyticsRangePreset,
} from "../../../shared/types/adminTypes";
import {
  loadPersonActivity,
  type PersonActivityQuery,
  type PersonActivityReport,
} from "../api/peopleRepository";

export type PersonActivityRange = UserAnalyticsRangePreset;
export type PersonActivityGrouping = UserAnalyticsGranularity;
export type PersonActivityView =
  | "idle"
  | "loading"
  | "ready"
  | "empty"
  | "partial"
  | "forbidden"
  | "missing"
  | "error";

export interface PersonActivityController {
  uid: string;
  range: PersonActivityRange;
  grouping: PersonActivityGrouping;
  startDate: string | null;
  endDate: string | null;
  /** Why a custom range cannot load yet, or null. */
  rangeIssue: string | null;
  view: PersonActivityView;
  report: PersonActivityReport | null;
  error: string | null;
  setRange: (value: PersonActivityRange) => void;
  setGrouping: (value: PersonActivityGrouping) => void;
  setStartDate: (value: string | null) => void;
  setEndDate: (value: string | null) => void;
  /** Loads the person's activity; the server logs each read. */
  load: () => void;
}

/**
 * One person's activity for People's detail pane: adminGetUserAnalytics
 * over a range, by day, week or month. Only an owner may read it, so for
 * anyone else this returns null and never calls the server. It loads only
 * when asked, because each read is logged.
 */
export function usePersonActivityController({
  canRead,
  uid,
}: {
  canRead: boolean;
  uid: string | null;
}): PersonActivityController | null {
  const [range, setRange] = useState<PersonActivityRange>("30d");
  const [grouping, setGrouping] = useState<PersonActivityGrouping>("day");
  const [startDate, setStartDate] = useState<string | null>(() => isoDay(29));
  const [endDate, setEndDate] = useState<string | null>(() => isoDay(0));
  const [requestedUid, setRequestedUid] = useState<string | null>(null);
  const rangeIssue = customRangeIssue(range, startDate, endDate);
  const query = useMemo(() => personActivityQuery({
    endDate, grouping, range, startDate, uid,
  }), [endDate, grouping, range, startDate, uid]);
  const enabled = canRead && uid !== null && requestedUid === uid &&
    rangeIssue === null;
  const report = useQuery({
    enabled,
    queryKey: adminQueryKeys.people.activity(JSON.stringify(query)),
    queryFn: () => loadPersonActivity(query),
  });
  const load = useCallback(() => {
    if (canRead && uid) setRequestedUid(uid);
  }, [canRead, uid]);
  if (!canRead || !uid) return null;
  const data = enabled && report.data?.scope.userId === uid ?
    report.data : null;
  const error = enabled && report.error ?
    messageFromError(report.error) : null;
  return {
    uid,
    range,
    grouping,
    startDate,
    endDate,
    rangeIssue,
    view: activityView({enabled, error, isPending: report.isPending, report: data}),
    report: data,
    error,
    setRange,
    setGrouping,
    setStartDate,
    setEndDate,
    load,
  };
}

/** The callable payload: dates only for a custom range. */
export function personActivityQuery({
  endDate,
  grouping,
  range,
  startDate,
  uid,
}: {
  endDate: string | null;
  grouping: PersonActivityGrouping;
  range: PersonActivityRange;
  startDate: string | null;
  uid: string | null;
}): PersonActivityQuery {
  const custom = range === "custom";
  return {
    userId: uid,
    rangePreset: range,
    granularity: grouping,
    startDate: custom ? startDate : null,
    endDate: custom ? endDate : null,
  };
}

function customRangeIssue(range: PersonActivityRange, startDate: string | null,
  endDate: string | null): string | null {
  if (range !== "custom") return null;
  if (!startDate || !endDate) return "Choose both start and end dates.";
  if (Date.parse(startDate) > Date.parse(endDate)) {
    return "Start date must be on or before end date.";
  }
  return null;
}

function activityView({enabled, error, isPending, report}: {
  enabled: boolean;
  error: string | null;
  isPending: boolean;
  report: PersonActivityReport | null;
}): PersonActivityView {
  if (!enabled) return "idle";
  if (error) {
    if (/permission|forbidden|unauthori[sz]ed/iu.test(error)) return "forbidden";
    if (/not[ -]?found|missing analytics/iu.test(error)) return "missing";
    return "error";
  }
  if (isPending || !report) return "loading";
  if (report.dataQuality.some((row) => row.state !== "ok")) return "partial";
  const active = report.summaryCards.some((metric) => metric.value !== 0) ||
    report.trend.some((point) =>
      Object.values(point.metrics).some((value) => value !== 0));
  return active ? "ready" : "empty";
}

function isoDay(daysAgo: number): string {
  const date = new Date();
  date.setUTCDate(date.getUTCDate() - daysAgo);
  return date.toISOString().slice(0, 10);
}

function messageFromError(error: unknown): string {
  if (error && typeof error === "object" && "message" in error) {
    const message = (error as {message?: unknown}).message;
    if (typeof message === "string" && message.trim()) return message;
  }
  return "Activity could not load.";
}
