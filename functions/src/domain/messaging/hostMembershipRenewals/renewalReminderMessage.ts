import {leadFirstName} from "../catchMessaging/catchTemplates";
import {pastDueGraceMillis} from "../../payments/hostMemberships/entitlement";
import {
  readMembership,
  readProgram,
} from "../../payments/hostMemberships/membershipStore";
import {
  parseRenewalReminderSubject,
  renewalReminderApplies,
  renewalTimeZoneFor,
  type RenewalReminderKind,
} from "../../payments/hostMemberships/renewals";
import type {
  HostMembershipDocument,
  HostMembershipProgramDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {BRAND, brandWebUrl} from "../../../platform/generated/brand";
import {formatMinorAmount} from "../transactional/money";
import type {
  MessageTypeDefinition,
  RenderedMessage,
} from "../transactional/registry";

export const renewalReminderMessageType =
  "hostMembershipRenewalReminder" as const;

/**
 * The link that opens the member's My memberships screen in the consumer
 * app, where a prepaid member renews. Prepaid members join only in the app,
 * so every recipient has it; only /app/... addresses open the app. A
 * provider's payment page cannot be linked instead: Khalti's expire.
 * @param {string} membershipId The membership.
 * @return {string} The link.
 */
export function renewalLink(membershipId: string): string {
  return brandWebUrl(`/app/memberships?m=${encodeURIComponent(
    membershipId)}`);
}

export function hostPausedOf(program: HostMembershipProgramDocument | null):
  boolean {
  const state = program?.billingPause.state;
  return state === "pausing" || state === "paused";
}

function formatDate(millis: number, timeZone: string): string {
  return new Intl.DateTimeFormat("en-US", {timeZone, day: "numeric",
    month: "long", year: "numeric"}).format(new Date(millis));
}

/**
 * What a renewal reminder says, in every lane. The platform sends it on the
 * organizer's behalf. It speaks of a renewal coming up (lead) or due (due),
 * never of a payment being late, and links to a fresh renewal checkout.
 * @param {object} input The membership, the reminder and who it is for.
 * @return {RenderedMessage} Email and WhatsApp content.
 */
export function renderRenewalReminder(input: {
  membershipId: string;
  membership: Pick<HostMembershipDocument, "planName" | "interval" |
    "priceInPaise" | "currency">;
  kind: RenewalReminderKind;
  periodEndMillis: number;
  organizerName: string | null;
  name: string | null;
}): RenderedMessage {
  const {membership, kind, periodEndMillis} = input;
  const firstName = leadFirstName(input.name);
  const organizer = input.organizerName ?? "your organizer";
  const zone = renewalTimeZoneFor(membership.currency);
  const renewalDate = formatDate(periodEndMillis, zone);
  const keepUntil = formatDate(periodEndMillis + pastDueGraceMillis, zone);
  const amount = formatMinorAmount(membership.priceInPaise,
    membership.currency);
  const period = membership.interval === "annual" ? "year" : "month";
  const link = renewalLink(input.membershipId);
  const behalf = input.organizerName ?
    `${BRAND.name} sends this reminder on behalf of ${input.organizerName}. ` +
      "For questions about your membership, contact them directly." :
    `${BRAND.name} sends this reminder on the organizer's behalf. For ` +
      "questions about your membership, contact them directly.";
  return {
    email: {
      subject: kind === "lead" ?
        `Your membership with ${organizer} is up for renewal` :
        `Your membership renewal with ${organizer} is due`,
      text: [
        `Hi ${firstName},`,
        "",
        kind === "lead" ?
          `Your ${membership.planName} membership with ${organizer} is up ` +
            `for renewal on ${renewalDate}.` :
          `Your ${membership.planName} membership with ${organizer} was up ` +
            `for renewal on ${renewalDate}, and your renewal is due. Renew ` +
            `by ${keepUntil} to keep your benefits.`,
        "",
        `Renewal: ${amount} for one more ${period}`,
        `Renew here: ${link}`,
        "",
        behalf,
      ].join("\n"),
    },
    whatsapp: {
      template: "host_membership_renewal_reminder",
      variables: {
        first_name: firstName,
        plan_name: membership.planName,
        organizer_name: input.organizerName ?? "your organizer",
        amount,
        renewal_date: renewalDate,
        renew_link: link,
      },
    },
  };
}

/**
 * hostMembershipRenewalReminder: the subject is
 * <membershipId>:<periodEndMillis>:<lead|due>. When it is sent, the
 * membership must still want it (renewalReminderApplies): a renewal, a
 * pending cancel or pause, or the organizer's billing pause stops it. The
 * member's address comes from their account.
 */
export const hostMembershipRenewalReminderMessage: MessageTypeDefinition = {
  type: renewalReminderMessageType,
  lanes: ["email", "whatsapp"],
  async resolve({db, tx, context, account}) {
    const subject = parseRenewalReminderSubject(context.subjectId);
    if (!subject || !context.uid) {
      return {kind: "stop", reason: "subjectUnavailable"};
    }
    let membership: HostMembershipDocument | null;
    try {
      membership = await readMembership(db, tx, subject.membershipId);
    } catch {
      membership = null;
    }
    if (!membership || membership.uid !== context.uid) {
      return {kind: "stop", reason: "subjectUnavailable"};
    }
    let program: HostMembershipProgramDocument | null;
    try {
      program = await readProgram(db, tx, membership.organizerId);
    } catch {
      program = null;
    }
    const [deletedSnap, organizerSnap] = await Promise.all([
      tx.get(db.collection("deletedUsers").doc(membership.uid)),
      tx.get(db.collection("organizers").doc(membership.organizerId)),
    ]);
    if (deletedSnap.exists) return {kind: "stop", reason: "accountDeleted"};
    if (!renewalReminderApplies(membership, subject, hostPausedOf(program))) {
      return {kind: "stop", reason: "renewalChanged"};
    }
    const user = await account(membership.uid);
    if (!user) return {kind: "stop", reason: "accountUnavailable"};
    if (user.disabled) return {kind: "stop", reason: "accountDisabled"};
    const organizerName = organizerSnap.data()?.name;
    return {
      kind: "ready",
      content: renderRenewalReminder({membershipId: subject.membershipId,
        membership, kind: subject.kind,
        periodEndMillis: subject.periodEndMillis,
        organizerName: typeof organizerName === "string" &&
          organizerName.trim() ? organizerName.trim().slice(0, 160) : null,
        name: user.displayName}),
      recipient: {email: user.email, phoneE164: user.phoneE164},
    };
  },
  async billedTo({db, context}) {
    const subject = parseRenewalReminderSubject(context.subjectId);
    const organizerId: unknown = subject ? (await db
      .collection("hostMemberships").doc(subject.membershipId).get())
      .data()?.organizerId : null;
    return typeof organizerId === "string" && organizerId ?
      {organizerId, eventId: null} : null;
  },
};
