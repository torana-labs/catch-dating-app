import {sampleOverview} from "../shared/api/sampleData";
import type {AdminActionExecutionRecord} from "../shared/types/adminTypes";

// Fixtures more than one feature's route stories use.

export const overview = sampleOverview;

export const actionExecutionRows: AdminActionExecutionRecord[] = [
  {
    schemaVersion: 1,
    executionId: "44ee2154-f136-4ff0-b903-7284732bb197",
    actionId: "events.list",
    callable: "adminListEventDetails",
    actorUid: "agent-release-audit",
    actorRoles: ["admin"],
    status: "succeeded",
    requestHash: "a".repeat(64),
    responseHash: "b".repeat(64),
    target: null,
    errorCode: null,
    errorMessage: null,
    cliVersion: "1.0.0",
    startedAt: "2026-07-23T08:29:42.000Z",
    finishedAt: "2026-07-23T08:29:43.000Z",
    updatedAt: "2026-07-23T08:29:43.000Z",
  },
  {
    schemaVersion: 1,
    executionId: "d84258b1-a59e-4a03-9001-ab1cfd94f189",
    actionId: "access.decide",
    callable: "adminDecideAccessApplication",
    actorUid: "agent-access-review",
    actorRoles: ["support"],
    status: "failed",
    requestHash: "d".repeat(64),
    responseHash: null,
    target: "sample-applicant",
    errorCode: "failed-precondition",
    errorMessage: "Application state changed after review was prepared.",
    cliVersion: "1.0.0",
    startedAt: "2026-07-23T08:20:00.000Z",
    finishedAt: "2026-07-23T08:20:01.000Z",
    updatedAt: "2026-07-23T08:20:01.000Z",
  },
  {
    schemaVersion: 1,
    executionId: "c746501d-2e41-4551-9b55-1c885b045eef",
    actionId: "events.update",
    callable: "adminUpdateEventDetails",
    actorUid: "agent-event-quality",
    actorRoles: ["admin"],
    status: "indeterminate",
    requestHash: "e".repeat(64),
    responseHash: null,
    target: "mumbai-mixer-1",
    errorCode: "ADMIN_CALLABLE_TIMEOUT",
    errorMessage: "The callable result was lost; inspect the event before retry.",
    cliVersion: "1.0.0",
    startedAt: "2026-07-23T08:10:00.000Z",
    finishedAt: "2026-07-23T08:10:30.000Z",
    updatedAt: "2026-07-23T08:10:30.000Z",
  },
];

export const noop = () => {
  // Storybook preview only; route-state mutation is covered by app/controller tests.
};

// Shared preview clock keeps queue ages at their reviewed capture date.
export const installReviewedQueueClock = () => {
  const realNow = Date.now;
  Date.now = () => Date.parse("2026-07-14T12:00:00.000Z");
  return () => {
    Date.now = realNow;
  };
};
