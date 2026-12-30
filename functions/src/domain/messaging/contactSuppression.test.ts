import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {ContactPermission} from
  "../../platform/contact/contactPermissions";
import type {OrganizerContactChannelStateDocument as ChannelState,
  OrganizerContactDocument as Contact} from
  "../../platform/generated/firestoreAdminTypes";
import {contactIdentitySuppression, contactReachSuppression} from
  "./contactSuppression";

const now = Timestamp.fromMillis(1_800_000_000_000);
const phone = "+919876543210";
const contact = {organizerId: "org", phoneE164: phone, linkedUid: "guest",
  identityState: "verified", identityConfidence: "verified",
  deletedAt: null, hiddenAt: null} as unknown as Contact;
const optedOut = {senderId: "org", granted: [], grants: {
  "whatsapp:marketing": {status: "optedOut"}}} as unknown as
  ContactPermission;
const reach = (input: Partial<Parameters<
  typeof contactReachSuppression>[0]> = {}) => contactReachSuppression({
  type: "organizerCampaign", organizerId: "org", contact, permission: null,
  channelState: null, now, ...input});

test("only a verified, linked and present contact is a person we can name",
  () => {
    assert.equal(contactIdentitySuppression(contact), null);
    assert.equal(contactIdentitySuppression(undefined), "deleted");
    assert.equal(contactIdentitySuppression({...contact, hiddenAt: now} as
      Contact), "deleted");
    assert.equal(contactIdentitySuppression({...contact, linkedUid: null} as
      Contact), "identityUnresolved");
  });

test("no answer is never read as a yes, and another organizer's isn't ours",
  () => {
    assert.equal(reach(), "unknownPermission");
    assert.equal(reach({permission: optedOut}), "optedOut");
    assert.equal(reach({permission: {...optedOut, senderId: "other"}}),
      "unknownPermission");
    assert.equal(reach({contact: {...contact, phoneE164: null} as Contact}),
      "invalidEndpoint");
  });

test("a STOP is named even when staff have also paused the number", () => {
  assert.equal(reach({permission: optedOut, channelState: {
    adminSuppressed: true, suppressionStatus: "optedOut"} as ChannelState}),
  "optedOut");
});
