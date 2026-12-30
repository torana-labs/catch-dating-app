import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {FakeFirestore} from "../../platform/testing/fakeFirestore";
import {BRAND} from "../../platform/generated/brand";
import {eventInviteToken, inviteLinkTokenHash,
  resolveEventInviteLandingHandler} from "./inviteLinks";

const at = (value: string) => Timestamp.fromMillis(Date.parse(value));
const token = eventInviteToken("invite-1");

async function land(runtimeAccess: Record<string, unknown> | undefined) {
  const db = new FakeFirestore({
    "eventInviteLinks/invite-1": {contractVersion: 2, eventId: "event-1",
      organizerId: "organizer-1", destinationKind: "eventRuntime",
      tokenHash: inviteLinkTokenHash(token), disabledAt: null,
      attributionWindowEndsAt: at("2026-08-20T12:00:00.000Z")},
    "events/event-1": {organizerId: "organizer-1",
      publicationState: "published", status: "active",
      startTime: at("2026-08-16T13:00:00.000Z"),
      endTime: at("2026-08-16T16:00:00.000Z"),
      meetingPoint: "The Courtyard", meetingLocation: {name: "The Courtyard"},
      eventFormat: {activityKind: "singlesMixer",
        customActivityLabel: "Sunday Social"},
      ...(runtimeAccess ? {runtimeAccess} : {})},
  });
  return resolveEventInviteLandingHandler({
    data: {inviteToken: token, sessionId: "session-12345678"}, rawRequest: {},
  } as CallableRequest<unknown>, {
    firestore: () => db.asFirestore(), checkRateLimit: async () => undefined,
    timestamp: () => at("2026-08-12T12:00:00.000Z"),
    serverTimestamp: () => at("2026-08-12T12:00:00.000Z") as never,
    increment: (value: number) => value as never,
  });
}

test("a link into event mode opens it only while event mode is on",
  async () => {
    const open = await land({enabled: true, publicRuntimeId: "runtime-1"});
    assert.equal(open.destinationUrl, `${BRAND.web.origin}/join/runtime-1/` +
      `#i=${encodeURIComponent(token)}`);
    for (const closed of [undefined, {enabled: false,
      publicRuntimeId: "runtime-1"}, {enabled: true}]) {
      await assert.rejects(land(closed), /no longer available/u);
    }
  });
