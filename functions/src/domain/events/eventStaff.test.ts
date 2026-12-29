import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {eventStaffDisplayName, grantEventStaffHandler} from "./eventStaff";

test("uses the Auth display name without a Consumer profile", () => {
  assert.equal(eventStaffDisplayName({displayName: "  Casey  "}), "Casey");
});

test("has a safe label when the Auth account has no display name", () => {
  assert.equal(eventStaffDisplayName({displayName: undefined}), "Event staff");
});

test("a judge can only give marks, and keeps any other access they had",
  async () => {
    const now = Timestamp.fromMillis(Date.UTC(2027, 0, 9, 8));
    const until = now.toMillis() + 3_600_000;
    const store = new AudienceTestStore({
      "events/event": {organizerId: "org", status: "active"},
      "organizers/org": {hostUserId: "host", hostUserIds: [],
        hostProfiles: []},
    } as never);
    const grant = async (phoneNumber: string, role?: string) => {
      const {members} = await grantEventStaffHandler({
        auth: {uid: "host", token: {}},
        data: {eventId: "event", phoneNumber, expiresAtMillis: until,
          ...role ? {role} : {}},
      } as never, {
        firestore: () => store.asFirestore(), now: () => now,
        checkRateLimit: async () => undefined,
        getUserByPhoneNumber: async (phone) =>
          ({uid: `u${phone.slice(-1)}`, displayName: "Casey"}) as never,
      });
      const uid = `u${phoneNumber.slice(-1)}`;
      const {role: saved, permissions} =
        store.docs[`eventStaffGrants/event__${uid}`] as
          {role: string; permissions: string[]};
      return {role: saved, permissions,
        isJudge: members.find((member) => member.uid === uid)?.isJudge};
    };
    assert.deepEqual(await grant("+919800000001", "judge"),
      {role: "judge", permissions: ["scoreContests"], isJudge: true});
    const door = await grant("+919800000002");
    assert.equal(door.role, "checkInOperator");
    assert.equal(door.isJudge, false);
    assert.deepEqual(await grant("+919800000002", "judge"),
      {role: "checkInOperator", isJudge: true,
        permissions: [...door.permissions, "scoreContests"]});
  });
