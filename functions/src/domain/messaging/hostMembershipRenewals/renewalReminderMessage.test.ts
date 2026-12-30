import assert from "node:assert/strict";
import test from "node:test";
import type {Firestore} from "firebase-admin/firestore";
import {FakeFirestore} from "../../../platform/operations/testFirestore";
import type {CatchTemplateName} from "../catchMessaging/catchTemplates";
import {CATCH_TEMPLATES} from "../catchMessaging/catchTemplates";
import type {EmailSubmission, TransactionalEmail} from
  "../../../platform/email/emailProvider";
import {hostMembershipId} from "../../payments/hostMemberships/ids";
import {
  parseRenewalReminderSubject,
  renewalReminderSubject,
} from "../../payments/hostMemberships/renewals";
import {
  dayMillis,
  plan,
  program,
} from "../../payments/hostMemberships/testFixture";
import type {HostMembershipDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {BRAND} from "../../../platform/generated/brand";
import type {BridgeConfig} from "../transactional/config";
import type {Channels} from "../transactional/channels";
import {messages, parseMessage} from "../transactional/model";
import type {AccountContact} from "../transactional/registry";
import {TransactionalMessageWorker} from "../transactional/worker";
import {renderRenewalReminder, renewalLink} from "./renewalReminderMessage";
import {renewalReminderPort} from "./renewalReminderPort";

const at = Date.UTC(2026, 11, 22, 5, 0, 0);
const organizerId = "organizer-1";
const uid = "member-1";
const membershipId = hostMembershipId(organizerId, uid);
const end = at + 2 * dayMillis;
const phone = "+9779800000001";
const address = "river.member@example.com";
const khaltiConnection = `kpc_${"b".repeat(32)}`;

const lanes = (email: boolean, whatsapp: boolean): BridgeConfig => ({
  lanes: {guestPaymentReceipt: {email: true, whatsapp: true},
    hostMembershipRenewalReminder: {email, whatsapp},
    paymentRequest: {email: false, whatsapp: false},
    eventRunUpdate: {email: false, whatsapp: false}},
  catchWhatsapp: {wabaId: "100", phoneNumberId: "200"},
});

function membership(overrides: Partial<HostMembershipDocument> = {}):
  HostMembershipDocument {
  const start = end - 30 * dayMillis;
  return {schemaVersion: 1, organizerId, uid,
    planId: "hmp_AbCdEfGhIjKlMnOpQrSt", planName: "Sunday Runners",
    interval: "monthly", status: "active", statusReason: null,
    priceInPaise: 150000, currency: "NPR", currentPeriodStartMillis: start,
    currentPeriodEndMillis: end, trialEndsAtMillis: null,
    cancelAtPeriodEnd: false, pause: null, pastDueSinceMillis: null,
    memberSinceMillis: start,
    tenure: {accumulatedMillis: 0, stretchStartedAtMillis: start},
    provider: "khalti", billing: "prepaid", providerSubscriptionId: null,
    providerPlanId: null, prepaid: {lastPaymentId: "mp_TestPayment1",
      atPeriodEnd: "remind", remindedPeriodEndMillis: null},
    payment: {provider: "khalti", moneyFlow: "hostCollected",
      providerAccountId: khaltiConnection, bindingId: khaltiConnection,
      mode: "live"},
    providerEventAtMillis: start, lastCheckoutId: "hmc_AbCdEfGhIjKlMnOpQrSt",
    revision: 1, createdAtMillis: start, updatedAtMillis: start,
    ...overrides};
}

function harness(config: BridgeConfig) {
  const db = new FakeFirestore();
  db.write(`organizers/${organizerId}`, {name: "Lantern Walks"});
  db.write("billingNoticeSettings/platform", {schemaVersion: 1,
    email: {provider: "resend", accountId: "acct-1",
      from: "reminders@example.com",
      credentialVersion: "projects/p/secrets/email/versions/1"},
    updatedAtMillis: 5});
  db.write(`hostMembershipPrograms/${organizerId}`, program({organizerId,
    memberCount: 1}) as unknown as Record<string, unknown>);
  db.write("hostMembershipPlans/hmp_AbCdEfGhIjKlMnOpQrSt", plan({
    organizerId, activeMemberCount: 1}) as unknown as
    Record<string, unknown>);
  db.write(`hostMemberships/${membershipId}`,
    membership() as unknown as Record<string, unknown>);
  const sentEmail: TransactionalEmail[] = [];
  const sentWhatsapp: Array<{to: string; template: CatchTemplateName;
    variables: Record<string, string>}> = [];
  const channels: Channels = {
    email: async () => async (message) => {
      sentEmail.push(message);
      return {kind: "accepted", providerMessageId: "email-1"} as
        EmailSubmission;
    },
    whatsapp: async () => async (to, template, variables) => {
      sentWhatsapp.push({to, template, variables});
      return "wamid-" + sentWhatsapp.length;
    },
  };
  const account: AccountContact = {uid, email: address, phoneE164: phone,
    displayName: "Asha Rao", disabled: false};
  const workerWith = (laneConfig: BridgeConfig) =>
    new TransactionalMessageWorker(db as unknown as Firestore, {
      config: () => laneConfig, channels, account: async () => account,
      now: () => at});
  const worker = workerWith(config);
  const port = renewalReminderPort(db as unknown as Firestore, config,
    async (ids) => {
      for (const id of ids) await worker.process(id);
    });
  const outbox = () => db.entries()
    .filter(([path]) => path.startsWith(messages + "/"))
    .map(([, value]) => parseMessage(value));
  return {db, workerWith, port, outbox, sentEmail, sentWhatsapp};
}

const lead = {membershipId, kind: "lead" as const, periodEndMillis: end,
  createdAtMillis: end - 3 * dayMillis};

test("the subject names the membership, the period end and the kind", () => {
  const subject = renewalReminderSubject(lead);
  assert.equal(subject, `${membershipId}:${end}:lead`);
  assert.deepEqual(parseRenewalReminderSubject(subject),
    {membershipId, periodEndMillis: end, kind: "lead"});
  assert.equal(parseRenewalReminderSubject(`${membershipId}:${end}:late`),
    null);
  assert.equal(parseRenewalReminderSubject("hm_x:1:due"), null);
});

test("a reminder speaks of a renewal and links a fresh renewal checkout",
  () => {
    const link = renewalLink(membershipId);
    assert.equal(link,
      `${BRAND.web.origin}/app/memberships?m=${membershipId}`);
    for (const kind of ["lead", "due"] as const) {
      const rendered = renderRenewalReminder({membershipId,
        membership: membership(), kind, periodEndMillis: end,
        organizerName: "Lantern Walks", name: "Asha Rao"});
      const text = rendered.email!.text;
      assert.match(text, /^Hi Asha,/u);
      assert.ok(text.includes("Sunday Runners"));
      assert.ok(text.includes("Rs 1,500 for one more month"));
      assert.ok(text.includes(link));
      assert.ok(text.includes("December 24, 2026"));
      assert.doesNotMatch(text + rendered.email!.subject,
        /past[ _]due|overdue|late/iu);
      assert.equal(rendered.whatsapp!.template,
        "host_membership_renewal_reminder");
      assert.deepEqual(Object.keys(rendered.whatsapp!.variables),
        CATCH_TEMPLATES.host_membership_renewal_reminder.snapshot
          .variableNames);
    }
    const due = renderRenewalReminder({membershipId,
      membership: membership(), kind: "due", periodEndMillis: end,
      organizerName: null, name: null});
    assert.equal(due.email!.subject,
      "Your membership renewal with your organizer is due");
    assert.ok(due.email!.text.includes("Renew by December 27, 2026"));
  });

test("a reminder is enqueued and sent once in each lane", async () => {
  const {port, outbox, sentEmail, sentWhatsapp, db} =
    harness(lanes(true, true));
  assert.equal(await port(lead, at), "queued");
  assert.equal(outbox().length, 2);
  assert.equal(sentEmail.length, 1);
  assert.equal(sentEmail[0].to, address);
  assert.equal(sentEmail[0].subject,
    "Your membership with Lantern Walks is up for renewal");
  assert.deepEqual(sentWhatsapp.map((send) => [send.to, send.template]),
    [[phone, "host_membership_renewal_reminder"]]);
  assert.equal(sentWhatsapp[0].variables.renew_link,
    renewalLink(membershipId));
  const stored = db.read(`hostMemberships/${membershipId}`) as unknown as
    HostMembershipDocument;
  assert.equal(stored.prepaid?.remindedPeriodEndMillis, end);
  // A repeat run enqueues and sends nothing new.
  assert.equal(await port(lead, at + 60_000), "skipped");
  assert.equal(outbox().length, 2);
  assert.equal(sentEmail.length, 1);
  assert.equal(sentWhatsapp.length, 1);
});

test("with the lane switches off nothing is enqueued to send", async () => {
  const {port, outbox, sentEmail, sentWhatsapp, db} =
    harness(lanes(false, false));
  assert.equal(await port(lead, at), "held");
  assert.equal(outbox().length, 0);
  assert.equal(sentEmail.length + sentWhatsapp.length, 0);
  const stored = db.read(`hostMemberships/${membershipId}`) as unknown as
    HostMembershipDocument;
  assert.equal(stored.prepaid?.remindedPeriodEndMillis, null);
});

test("a lane switched off after enqueuing is never sent", async () => {
  const {db, outbox, sentEmail, workerWith} = harness(lanes(true, false));
  const enqueueOnly = renewalReminderPort(db as unknown as Firestore,
    lanes(true, false));
  assert.equal(await enqueueOnly(lead, at), "queued");
  const off = workerWith(lanes(false, false));
  for (const message of outbox()) await off.process(message.messageId);
  assert.equal(sentEmail.length, 0);
});

test("a renewal paid before the send stops the reminder", async () => {
  const {db, port, outbox, sentEmail, sentWhatsapp, workerWith} =
    harness(lanes(true, true));
  const enqueueOnly = renewalReminderPort(db as unknown as Firestore,
    lanes(true, true));
  assert.equal(await enqueueOnly(lead, at), "queued");
  db.write(`hostMemberships/${membershipId}`, membership({
    currentPeriodStartMillis: end,
    currentPeriodEndMillis: end + 31 * dayMillis}) as unknown as
    Record<string, unknown>);
  const worker = workerWith(lanes(true, true));
  for (const message of outbox()) {
    assert.equal((await worker.process(message.messageId)).status, "done");
  }
  assert.equal(sentEmail.length + sentWhatsapp.length, 0);
  // The port itself refuses a reminder the membership no longer wants.
  assert.equal(await port(lead, at), "skipped");
});
