import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {AudienceTestStore} from "../audience/organizerAudienceTestStore";
import {listRemovedOrganizerContactsHandler} from
  "./organizerRemovedContacts";

const contact = (over: Record<string, unknown> = {}) => ({
  organizerId: "org-1", displayName: "Ananya", displayNameOverride: null,
  identityState: "unlinked", deletedAt: null, hiddenAt: Timestamp.fromMillis(1),
  revision: 3, phoneE164: "+919800000001", ...over,
});

async function removed(
  contacts: Record<string, Record<string, unknown>>, uid = "host-1"
) {
  const store = new AudienceTestStore({
    "organizers/org-1": {ownerUserId: "host-1", hostUserIds: ["host-1"],
      hostProfiles: []},
    ...Object.fromEntries(Object.entries(contacts).map(([id, data]) =>
      [`organizerContacts/${id}`, data])),
  });
  return listRemovedOrganizerContactsHandler(
    {auth: {uid}, data: {organizerId: "org-1"}} as CallableRequest<unknown>,
    {firestore: () => store.asFirestore(),
      checkRateLimit: async () => undefined});
}

test("lists removed people, latest first, and only what a restore needs",
  async () => {
    const result = await removed({
      early: contact({hiddenAt: Timestamp.fromMillis(100)}),
      late: contact({hiddenAt: Timestamp.fromMillis(200),
        displayNameOverride: "Anu"}),
      shown: contact({hiddenAt: null}),
      deleted: contact({deletedAt: Timestamp.fromMillis(300)}),
      merged: contact({identityState: "merged"}),
      elsewhere: contact({organizerId: "org-2"}),
    });
    assert.deepEqual(result, {organizerId: "org-1", truncated: false, people: [
      {contactId: "late", displayName: "Anu", removedAtMillis: 200,
        revision: 3},
      {contactId: "early", displayName: "Ananya", removedAtMillis: 100,
        revision: 3},
    ]});
  });

test("says when more people were removed than it lists", async () => {
  const many = Object.fromEntries(Array.from({length: 101}, (_, index) =>
    [`person-${index}`, contact({hiddenAt: Timestamp.fromMillis(index + 1)})]));
  const result = await removed(many);
  assert.equal(result.people.length, 100);
  assert.equal(result.truncated, true);
});

test("only the organizer's managers read it", async () => {
  await assert.rejects(removed({one: contact()}, "stranger"),
    (error: unknown) => error instanceof HttpsError &&
      error.code === "permission-denied");
});
