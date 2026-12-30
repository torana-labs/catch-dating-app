import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";

const toolDir = path.dirname(fileURLToPath(import.meta.url));
const businessRules = JSON.parse(
  fs.readFileSync(
    path.resolve(toolDir, "../contracts/business_rules.json"),
    "utf8"
  )
);

const MINUTE_MS = 60 * 1000;
const USER_SCHEDULE_STATUSES = new Set(["signedUp", "waitlisted", "attended"]);

export const EVENT_MAX_DURATION_MINUTES =
  businessRules.eventScheduling.maxDurationMinutes;
export function scheduleComplianceIssues({
  events,
  participations = [],
}) {
  const issues = [];
  const eventWindows = new Map();
  for (const event of events) {
    try {
      const window = eventWindow(event);
      eventWindows.set(window.eventId, window);
      validateEventWindow(window, issues);
    } catch (error) {
      issues.push({
        code: "invalid-event-schedule-shape",
        path: event.path ?? `events/${event.id ?? "unknown"}`,
        message: error.message,
      });
    }
  }

  const activeEventsByOrganizer = groupBy(
    [...eventWindows.values()].filter((event) => event.status !== "cancelled"),
    (event) => event.organizerId
  );
  for (const organizerEvents of activeEventsByOrganizer.values()) {
    forEachOverlappingPair(organizerEvents, (first, second) => {
      issues.push({
        code: "club-schedule-overlap",
        path: `events/${second.eventId}`,
        message:
          `Club ${second.organizerId} has overlapping events ` +
          `${first.eventId} and ${second.eventId}.`,
      });
    });
  }

  const scheduledParticipations = [];
  for (const participation of participations) {
    const data = participation.data ?? participation.doc ?? participation;
    if (!USER_SCHEDULE_STATUSES.has(data.status)) continue;
    const event = eventWindows.get(data.eventId);
    if (!event) {
      issues.push({
        code: "missing-participation-event",
        path: participation.path ?? `eventBookings/${participation.id ?? "unknown"}`,
        message: `Participation references missing events/${data.eventId}.`,
      });
      continue;
    }
    if (event.status === "cancelled") {
      issues.push({
        code: "scheduled-participation-cancelled-event",
        path: participation.path ?? `eventBookings/${participation.id ?? "unknown"}`,
        message: `Scheduled participation references cancelled events/${event.eventId}.`,
      });
      continue;
    }
    scheduledParticipations.push({
      uid: data.uid,
      eventId: data.eventId,
      organizerId: data.organizerId ?? event.organizerId,
      startTimeMillis: event.startTimeMillis,
      endTimeMillis: event.endTimeMillis,
      path: participation.path ?? `eventBookings/${participation.id ?? `${data.eventId}_${data.uid}`}`,
    });
  }

  const participationsByUser = groupBy(scheduledParticipations, (item) => item.uid);
  for (const userParticipations of participationsByUser.values()) {
    forEachOverlappingPair(userParticipations, (first, second) => {
      issues.push({
        code: "user-event-schedule-overlap",
        path: second.path,
        message:
          `User ${second.uid} has overlapping event participations ` +
          `${first.eventId} and ${second.eventId}.`,
      });
    });
  }

  return issues;
}

export function assertScheduleCompliance(params) {
  const issues = scheduleComplianceIssues(params);
  if (issues.length > 0) {
    throw new Error(
      "Demo schedule data violates event schedule policy:\n" +
      issues.map((issue) => `- ${issue.code}: ${issue.message}`).join("\n")
    );
  }
}

export async function assertNoUserEventScheduleConflictInFirestore({
  db,
  uid,
  event,
}) {
  const next = eventWindow(event);
  const participationSnap = await db.collection("eventBookings")
    .where("uid", "==", uid)
    .get();
  for (const doc of participationSnap.docs) {
    const data = doc.data();
    if (!USER_SCHEDULE_STATUSES.has(data.status) || data.eventId === next.eventId) {
      continue;
    }
    const eventSnap = await db.collection("events").doc(data.eventId).get();
    if (!eventSnap.exists) continue;
    const existing = eventWindow({
      id: eventSnap.id,
      path: eventSnap.ref?.path ?? `events/${eventSnap.id}`,
      data: eventSnap.data(),
    });
    if (existing.status !== "cancelled" && intervalsOverlap(
      next.startTimeMillis,
      next.endTimeMillis,
      existing.startTimeMillis,
      existing.endTimeMillis
    )) {
      throw new Error(
        `User ${uid} already has a scheduled participation for ` +
        `${existing.eventId} during events/${next.eventId}.`
      );
    }
  }
}

function eventWindow(event) {
  const data = event.data ?? event.doc ?? event;
  const eventId = event.id ?? data.id;
  const organizerId = event.organizerId ?? data.organizerId;
  if (typeof eventId !== "string") throw new Error("event id must be a string.");
  if (typeof organizerId !== "string") {
    throw new Error(`events/${eventId} organizerId must be a string.`);
  }
  return {
    eventId,
    organizerId,
    status: data.status ?? "active",
    data,
    path: event.path ?? `events/${eventId}`,
    startTimeMillis: timestampMillis(data.startTime),
    endTimeMillis: timestampMillis(data.endTime),
  };
}

function validateEventWindow(window, issues = null) {
  const add = (code, message) => {
    const issue = {code, path: window.path, message};
    if (issues) issues.push(issue);
    else throw new Error(message);
  };
  if (window.endTimeMillis <= window.startTimeMillis) {
    add("invalid-event-time", `${window.path} endTime must be after startTime.`);
  }
  const durationMinutes = (window.endTimeMillis - window.startTimeMillis) / MINUTE_MS;
  if (durationMinutes > EVENT_MAX_DURATION_MINUTES) {
    add(
      "event-duration-too-long",
      `${window.path} lasts ${durationMinutes} minutes; max is ` +
        `${EVENT_MAX_DURATION_MINUTES}.`
    );
  }
}

function timestampMillis(value) {
  if (value instanceof Date) return value.getTime();
  if (typeof value === "number") return value;
  if (value && typeof value.toMillis === "function") return value.toMillis();
  throw new Error("startTime and endTime must be timestamps, dates, or millis.");
}

function forEachOverlappingPair(items, callback) {
  const sorted = [...items].sort((a, b) =>
    a.startTimeMillis - b.startTimeMillis || a.endTimeMillis - b.endTimeMillis
  );
  for (let i = 0; i < sorted.length; i += 1) {
    for (let j = i + 1; j < sorted.length; j += 1) {
      if (sorted[j].startTimeMillis >= sorted[i].endTimeMillis) break;
      if (intervalsOverlap(
        sorted[i].startTimeMillis,
        sorted[i].endTimeMillis,
        sorted[j].startTimeMillis,
        sorted[j].endTimeMillis
      )) {
        callback(sorted[i], sorted[j]);
      }
    }
  }
}

function intervalsOverlap(startA, endA, startB, endB) {
  return startA < endB && startB < endA;
}

function groupBy(values, keyFn) {
  const result = new Map();
  for (const value of values) {
    const key = keyFn(value);
    if (!result.has(key)) result.set(key, []);
    result.get(key).push(value);
  }
  return result;
}
