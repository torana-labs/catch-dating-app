import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {effectiveContactKeys, type ContactGrant, type ContactPermission} from
  "../../../platform/contact/contactPermissions";
import {channelRefusal} from "../../../platform/messaging/channelRefusal";
import type {MessageType} from "../../../platform/messaging/messageTypes";
import {FormPaymentTestStore} from
  "../../forms/formPayments/formPaymentTestStore";
import {CATCH_ENDPOINT_STOPS} from "../catchMessaging/whatsappEndpointStops";
import {catchEndpointHash, catchStopId} from
  "../catchMessaging/whatsappReply";
import {ourWhatsappPermission} from "./whatsappPermission";

const phone = "+919000000001";
const scope = {wabaId: "1", phoneNumberId: "2"};
const offers = "whatsapp:marketing";
const bookings = "whatsapp:eventOperations";

const yes = (at: number, endpointE164 = phone): ContactGrant => ({
  status: "optedIn", endpointE164, receiptId: `yes-${at}`,
  termsVersion: "catch-booking-whatsapp-v1", source: "participantSettings",
  updatedAt: Timestamp.fromMillis(at)});
const no = (at: number, receiptId = `no-${at}`): ContactGrant => ({
  status: "optedOut", endpointE164: null, receiptId, termsVersion: null,
  source: "participantSettings", updatedAt: Timestamp.fromMillis(at)});

/** What a person with these answers said about one kind of message. */
async function said(grants: ContactPermission["grants"] | null, {
  type = "bookingConfirmed" as MessageType, uid = "person" as string | null,
  everything = false, stopped = false} = {}) {
  const store = new FormPaymentTestStore();
  const db = store as unknown as FirebaseFirestore.Firestore;
  if (grants) {
    store.records.set("users/person/contactPermissions/catch", {
      senderKind: "catch", senderId: "catch", grants,
      granted: effectiveContactKeys(grants), updatedAt: Timestamp.now()});
    for (const grant of Object.values(grants)) {
      store.records.set(`contactPermissionReceipts/${grant!.receiptId}`, {
        senderKind: "catch", ...(everything ? {} : {purpose: "marketing"})});
    }
  }
  if (stopped) {
    store.records.set(`${CATCH_ENDPOINT_STOPS}/` +
      catchStopId(scope, catchEndpointHash(phone)), {});
  }
  return ourWhatsappPermission((ref) => ref.get(), db,
    {type, scope, uid, phoneE164: phone});
}

test("a yes to offers is no yes to booking messages", async () => {
  for (const type of ["bookingConfirmed", "eventChanged", "eventCancelled",
    "eventReminder", "guestPaymentReceipt", "paymentRequest"] as const) {
    assert.equal(await said({[offers]: yes(1)}, {type}), "unknown", type);
    assert.equal(await said({[bookings]: yes(1)}, {type}), "granted", type);
  }
  assert.equal(await said(null), "unknown");
  assert.equal(await said({[bookings]: yes(1)}, {uid: null}), "unknown");
  assert.equal(await said({[bookings]: yes(1, "+919000000002")}), "unknown");
  // So a booking message may not use WhatsApp, even once it is switched on.
  assert.notEqual(channelRefusal("bookingConfirmed", "whatsapp",
    {phoneE164: phone, reachable: true, permission: "unknown"}), null);
});

test("a no to offers leaves booking messages alone, and the other way round",
  async () => {
    assert.equal(await said({[offers]: no(2)}), "unknown");
    assert.equal(await said({[offers]: no(2), [bookings]: yes(1)}), "granted");
    assert.equal(await said({[offers]: yes(1), [bookings]: no(2)}), "stopped");
    // Not about a booking, so that answer doesn't count for it.
    for (const type of ["cityOpening",
      "hostMembershipRenewalReminder"] as const) {
      assert.equal(await said({[bookings]: no(2)}, {type}), "unknown", type);
      assert.equal(await said({[bookings]: yes(1)}, {type}), "unknown", type);
    }
  });

test("stopping everything stops booking messages, until a later yes to them",
  async () => {
    const everything = true;
    // Withdrawn before bookings had a question of their own.
    assert.equal(await said({[offers]: no(2)}, {everything}), "stopped");
    const again = {[offers]: no(2), [bookings]: yes(3)};
    assert.equal(await said(again, {everything}), "granted");
    assert.equal(await said(again, {everything, type: "cityOpening"}),
      "stopped");
    // STOP sent to the number itself has no way back but support.
    assert.equal(await said(again, {stopped: true}), "stopped");
  });
