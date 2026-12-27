/* eslint-disable max-len */
import assert from "node:assert/strict";
import test from "node:test";
import {deleteRunnerOneWith} from "./accountDeletionTestHarness";
import {accountDeletionContextSteps} from "../../entries/safety/wiring/accountDeletion";

// runner-1 is the deleted account; runner-2 is another guest.

const updatesOf = (harness: Awaited<ReturnType<typeof deleteRunnerOneWith>>, path: string) =>
  harness.updateWrites.filter((write) => write.path === path).map((write) => write.data);

test("deletion takes the account's name off the links it shares and keeps their totals", async () => {
  const harness = await deleteRunnerOneWith({
    // Made before the owner moved to the server-only record.
    "eventInviteLinks/earlier": {organizerId: "org-1", linkKind: "attendeeReferrer", hostUid: "runner-1",
      ownerUid: "runner-1", ownerContactId: "contact-1", openCount: 4},
    "eventInviteLinks/current": {organizerId: "org-1", linkKind: "attendeeReferrer", hostUid: "org-1", openCount: 2},
    "eventInviteLinkSecrets/current": {ownerUid: "runner-1", ownerContactId: "contact-1", token: "t"},
    "eventInviteLinks/other": {organizerId: "org-1", hostUid: "host-1", ownerUid: "runner-2", openCount: 1},
  }, accountDeletionContextSteps);
  const [earlier] = updatesOf(harness, "eventInviteLinks/earlier");
  assert.deepEqual([earlier.ownerUid, earlier.ownerContactId, earlier.hostUid], [null, null, "org-1"]);
  assert.equal(earlier.openCount, undefined);
  const [current] = updatesOf(harness, "eventInviteLinkSecrets/current");
  assert.deepEqual([current.ownerUid, current.ownerContactId], [null, null]);
  assert.deepEqual(updatesOf(harness, "eventInviteLinks/other"), []);
  assert.ok(!harness.deletedPublicDocs.some((path) => path.startsWith("eventInviteLink")));
});

test("deletion ends the invitations sent to the account, wherever they keep its contact id", async () => {
  const harness = await deleteRunnerOneWith({
    "organizerContacts/contact-1": {organizerId: "org-1", linkedUid: "runner-1"},
    "organizerContacts/contact-2": {organizerId: "org-1", linkedUid: "runner-2"},
    "eventInviteLinks/earlier": {linkKind: "directRecipient", intendedRecipientContactId: "contact-1", openCount: 3, disabledAt: null},
    "eventInviteLinkSecrets/earlier": {token: "t1"},
    "eventInviteLinks/current": {linkKind: "directRecipient", openCount: 0, disabledAt: null},
    "eventInviteLinkSecrets/current": {intendedRecipientContactId: "contact-1", token: "t2", openCount: 5},
    // Its event was deleted, and the row with it.
    "eventInviteLinkSecrets/orphan": {intendedRecipientContactId: "contact-1", token: "t3"},
    "eventInviteLinkSecrets/other": {intendedRecipientContactId: "contact-2", token: "t4"},
  }, accountDeletionContextSteps);
  for (const id of ["earlier", "current"]) {
    assert.ok(harness.deletedPublicDocs.includes(`eventInviteLinkSecrets/${id}`), id);
    const [patch] = updatesOf(harness, `eventInviteLinks/${id}`);
    assert.deepEqual([patch.intendedRecipientContactId, patch.openCount], [null, 0], id);
    assert.ok(patch.disabledAt, `${id} stops working`);
  }
  assert.ok(harness.deletedPublicDocs.includes("eventInviteLinkSecrets/orphan"));
  assert.deepEqual(updatesOf(harness, "eventInviteLinks/orphan"), [], "a missing row would fail the whole deletion");
  assert.ok(!harness.deletedPublicDocs.includes("eventInviteLinkSecrets/other"));
});

test("deletion follows the account's contacts through merges, and stops at someone else's", async () => {
  const sentTo = (contactId: string) => ({
    [`eventInviteLinks/to-${contactId}`]: {linkKind: "directRecipient", openCount: 0, disabledAt: null},
    [`eventInviteLinkSecrets/to-${contactId}`]: {intendedRecipientContactId: contactId, token: contactId},
    [`trackedLinks/to-${contactId}`]: {subject: {kind: "organizerContact", id: contactId}},
    [`trackedLinks/to-${contactId}/trackedLinkEvents/open-1`]: {type: "opened"},
  });
  const harness = await deleteRunnerOneWith({
    // first → second → linked → survivor, and only one of them says who it is.
    "organizerContacts/first": {organizerId: "org-1", linkedUid: null, mergedIntoContactId: "second"},
    "organizerContacts/second": {organizerId: "org-1", linkedUid: null, mergedIntoContactId: "linked"},
    "organizerContacts/linked": {organizerId: "org-1", linkedUid: "runner-1", mergedIntoContactId: "survivor"},
    "organizerContacts/survivor": {organizerId: "org-1", linkedUid: null, mergedIntoContactId: null},
    // Linked to someone else, so not this account's even though it was merged.
    "organizerContacts/other": {organizerId: "org-1", linkedUid: "runner-2", mergedIntoContactId: "survivor"},
    "organizerContacts/stranger": {organizerId: "org-1", linkedUid: null, mergedIntoContactId: null},
    ...sentTo("first"), ...sentTo("second"), ...sentTo("linked"), ...sentTo("survivor"),
    ...sentTo("other"), ...sentTo("stranger"),
  }, accountDeletionContextSteps);
  const gone = harness.deletedPublicDocs.filter((path) => /^(eventInviteLinkSecrets|trackedLinks)\//u.test(path)).sort();
  assert.deepEqual(gone, ["first", "second", "linked", "survivor"].flatMap((id) => [`eventInviteLinkSecrets/to-${id}`,
    `trackedLinks/to-${id}`, `trackedLinks/to-${id}/trackedLinkEvents/open-1`]).sort());
  assert.deepEqual(updatesOf(harness, "eventInviteLinks/to-other"), []);
  assert.deepEqual(updatesOf(harness, "eventInviteLinks/to-stranger"), []);
});

test("deletion removes the account's site links with their opens", async () => {
  const harness = await deleteRunnerOneWith({
    "organizerContacts/contact-1": {organizerId: "org-1", linkedUid: "runner-1"},
    "trackedLinks/sent": {subject: {kind: "organizerContact", id: "contact-1"}},
    "trackedLinks/sent/trackedLinkEvents/open-1": {type: "opened"},
    "trackedLinks/shared": {subject: {kind: "appUser", id: "runner-1"}},
    "trackedLinks/other": {subject: {kind: "appUser", id: "runner-2"}},
    // The same id under another kind is someone else.
    "trackedLinks/sales": {subject: {kind: "salesAccount", id: "runner-1"}},
  }, accountDeletionContextSteps);
  const gone = harness.deletedPublicDocs.filter((path) => path.startsWith("trackedLinks/")).sort();
  assert.deepEqual(gone, ["trackedLinks/sent", "trackedLinks/sent/trackedLinkEvents/open-1", "trackedLinks/shared"]);
});
