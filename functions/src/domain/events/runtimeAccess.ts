import type {EventDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {randomId} from "../../platform/records/randomId";

export type EventRuntimeAccess = NonNullable<EventDocument["runtimeAccess"]>;

/** A new address for one event's guest event-day page. */
export const newPublicRuntimeId = (): string => randomId(24);

/** The guest event-day page's switch, as every way of making an event saves
 * it: a public id only while the page is on.
 */
export function eventRuntimeAccess(params: {
  enabled: boolean;
  walkInPolicy: EventRuntimeAccess["walkInPolicy"];
  publicId?: () => string;
}): EventRuntimeAccess {
  const publicId = params.publicId ?? newPublicRuntimeId;
  return {
    enabled: params.enabled,
    publicRuntimeId: params.enabled ? publicId() : null,
    walkInPolicy: params.walkInPolicy,
    termsVersion: "event-runtime-v1",
  };
}

/** Turns the guest event-day page on when an event is first published. An
 * event that already has a saved choice keeps it, so links stay valid when
 * it is unpublished and published again. Where tickets are sold elsewhere,
 * the guest list here can be behind, so the host may let walk-ins in.
 */
export function publishedRuntimeAccessPatch(
  event: Pick<EventDocument, "runtimeAccess" | "externalBooking">
): Partial<EventDocument> {
  if (event.runtimeAccess !== undefined) return {};
  return {runtimeAccess: eventRuntimeAccess({enabled: true,
    walkInPolicy: event.externalBooking === undefined ?
      "deny" : "hostApproval"})};
}
