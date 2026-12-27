import type {
  MomentAction,
  MomentApproval,
  MomentDefinition,
} from "./momentModel";

/** A travel leg whose flight status can disrupt the program. */
export interface LegTemplateInput {
  programId: string;
  legId: string;
  name?: string;
  /** Function context carried on the condition trigger, if any. */
  functionId?: string;
  /** Set when the context function is cancelled; omits the moment. */
  functionCancelled?: boolean;
}

/** Options for the staffAttention alert factories. */
export interface StaffAlertOptions {
  /** Staff duty both the audience and the action route to. */
  duty?: string;
  severity?: Extract<MomentAction, {kind: "staffAttention"}>["severity"];
  /** Attention title template override. */
  titleTemplate?: string;
  /** Duty scope override. Defaults to everyone who holds the duty. */
  scopeIds?: ReadonlyArray<string> | null;
  name?: string;
  armedBy?: MomentApproval;
}

/** Alerts dispatchers to a disrupted flight. @feature flight-tracking */
export function flightDisruptionAlert(
  leg: LegTemplateInput,
  opts: StaffAlertOptions = {},
): MomentDefinition | null {
  if (leg.functionCancelled) return null;
  requireId(leg.programId, "programId");
  requireId(leg.legId, "legId");
  const display = leg.name ?? leg.legId;
  const duty = opts.duty ?? "transportDispatcher";
  requireId(duty, "duty");
  return {
    momentId: `${leg.programId}_${leg.legId}_flight_disruption_alert`,
    scope: {kind: "program", programId: leg.programId},
    name: opts.name ?? `${display} flight disruption alert`,
    initiation: {
      kind: "triggered",
      triggerKind: "flightDisrupted",
      functionId: leg.functionId ?? null,
    },
    audience: {
      kind: "staffDuty",
      duty,
      // No duty is held for one flight, so every dispatcher hears about it.
      scopeIds: opts.scopeIds ?? null,
    },
    action: {
      kind: "staffAttention",
      duty,
      severity: opts.severity ?? "urgent",
      titleTemplate: opts.titleTemplate ??
        `Flight disruption on ${display} — rework transport`,
    },
    sense: "audience",
    ...lifecycle(opts.armedBy),
    origin: "organizer",
    revision: 1,
  };
}

// --- Event-scope system defaults ------------------------------------------
// These replace the bespoke sendEventReminders cron: a Catch event gets a
// T-15m push reminder for booked guests and, two hours after it ends, a
// feedback request for checked-in guests, both as armed system defaults.
// Push actions gate on the user's own notification preferences at send time.

/** The host's close-out thank-you moment for an event (eventSuccess). */
export function closeOutThankYouMomentId(eventId: string): string {
  return `${eventId}_close_out_thank_you`;
}

/** Event descriptor for system-default moments. */
export interface EventTemplateInput {
  eventId: string;
  name?: string;
}

/** Options for event system defaults; arming is implied. */
export interface EventDefaultOptions {
  /** Minutes relative to the anchor; reminder defaults to -15. */
  offsetMinutes?: number;
  name?: string;
  armedBy?: MomentApproval;
}

export function eventStartReminder(
  event: EventTemplateInput,
  opts: EventDefaultOptions = {},
): MomentDefinition {
  requireId(event.eventId, "eventId");
  const offsetMinutes = opts.offsetMinutes ?? -15;
  requireOffset(offsetMinutes);
  const display = event.name ?? "your event";
  return {
    momentId: `${event.eventId}_event_start_reminder`,
    scope: {kind: "event", eventId: event.eventId},
    name: opts.name ?? `${display} starts soon`,
    initiation: {
      kind: "anchored",
      anchorKind: "scopeStart",
      anchorId: null,
      offsetMinutes,
    },
    sense: "individual",
    audience: {kind: "eventParticipants", statuses: ["signedUp"]},
    action: {
      kind: "push",
      notificationType: "eventReminder",
      preferenceKey: "eventReminders",
    },
    ...lifecycle(opts.armedBy),
    origin: "systemDefault",
    revision: 1,
  };
}

/** Asks checked-in guests to rate the event. Only checked-in guests may
 *  review an event (createEventReview), so booked guests who were never
 *  checked in get no prompt they could not act on. */
export function eventFeedbackPrompt(
  event: EventTemplateInput,
  opts: EventDefaultOptions = {},
): MomentDefinition {
  requireId(event.eventId, "eventId");
  const offsetMinutes = opts.offsetMinutes ?? 2 * 60;
  requireOffset(offsetMinutes);
  const display = event.name ?? "your event";
  return {
    momentId: `${event.eventId}_event_feedback_prompt`,
    scope: {kind: "event", eventId: event.eventId},
    name: opts.name ?? `How was ${display}?`,
    initiation: {
      kind: "anchored",
      anchorKind: "scopeEnd",
      anchorId: null,
      offsetMinutes,
    },
    sense: "individual",
    audience: {kind: "eventParticipants", statuses: ["attended"]},
    action: {
      kind: "push",
      notificationType: "eventFeedback",
      preferenceKey: "eventReminders",
    },
    ...lifecycle(opts.armedBy),
    origin: "systemDefault",
    revision: 1,
  };
}

function lifecycle(
  armedBy: MomentApproval | undefined,
): Pick<MomentDefinition, "status" | "approval"> {
  return armedBy === undefined ?
    {status: "draft", approval: null} :
    {status: "armed", approval: armedBy};
}

function requireId(value: string, field: string): void {
  if (typeof value !== "string" || value.trim().length === 0) {
    throw new RangeError(`Moment template ${field} must be non-empty.`);
  }
}

function requireOffset(offsetMinutes: number): void {
  if (!Number.isSafeInteger(offsetMinutes)) {
    throw new RangeError(
      "Moment template offsets must be safe-integer minutes.");
  }
}
