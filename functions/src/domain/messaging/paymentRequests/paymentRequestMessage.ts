import {leadFirstName} from "../catchMessaging/catchTemplates";
import {offerCollectionMethod} from
  "../../formats/eventSetupPreferences/offerCollectionMethod";
import type {EventOffer} from "../../forms/organizerEventOffers/eventOfferDomain";
import {parseStoredEventOffer} from
  "../../forms/organizerEventOffers/eventOfferFirestoreRepository";
import {organizerContactChannelStateId} from
  "../../audience/contactChannelState";
import {hashEndpoint} from "../../../platform/delivery/endpointHash";
import {organizerPaymentLink} from "../../../platform/payments/paymentLink";
import {
  contactPermissionRef, contactPermissionStatus, readContactPermission,
} from "../../../platform/contact/contactPermissions";
import {timestampMillis} from "../../../platform/records/dates";
import type {
  EventDocument, OrganizerContactChannelStateDocument,
  OrganizerContactDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {BRAND} from "../../../platform/generated/brand";
import {whatsappStopId} from "../../../platform/contact/organizerWhatsappStops";
import {formatMinorAmount} from "../transactional/money";
import type {
  MessageTypeDefinition,
  RenderedMessage,
} from "../transactional/registry";

/** One generation of an offer: a reissued offer is a new request. */
export interface PaymentRequestSubject {
  offerId: string;
  generation: number;
}

export const paymentRequestSubject = (subject: PaymentRequestSubject) =>
  `${subject.offerId}:${subject.generation}`;

/**
 * The offer generation a subject names, or null when it names none.
 * @param {string} subjectId The message's subject.
 * @return {PaymentRequestSubject|null} The offer and its generation.
 */
export function parsePaymentRequestSubject(subjectId: string):
  PaymentRequestSubject | null {
  const match = /^([A-Za-z0-9_-]{1,160}):([1-9][0-9]{0,15})$/u
    .exec(subjectId);
  const generation = Number(match?.[2]);
  return match && Number.isSafeInteger(generation) ?
    {offerId: match[1], generation} : null;
}

type HowToPay = {kind: "link"; url: string} |
  {kind: "instructions"; text: string};

/**
 * How an offer asks the guest to pay off-checkout: the organizer's payment
 * link or their written instructions. Null for a free offer, and for Catch
 * checkout, whose link is a one-time invitation made when the organizer
 * shares it.
 * @param {object} snapshot The offer's payment snapshot.
 * @return {HowToPay|null} The link or the instructions.
 */
export function howToPay(
  snapshot: EventOffer["paymentSnapshot"],
): HowToPay | null {
  if (!snapshot.expectedAmountMinor || snapshot.currency === null) {
    return null;
  }
  switch (offerCollectionMethod(snapshot)) {
  case "paymentLink": {
    const stored = snapshot.collectionMode === "personalRequest" ?
      snapshot.personalPaymentLink : snapshot.reusablePaymentPageUrl;
    const url = stored === null ? null : organizerPaymentLink(stored);
    return url ? {kind: "link", url} : null;
  }
  case "localTransfer": {
    const text = snapshot.paymentInstructions?.trim();
    return text ? {kind: "instructions", text} : null;
  }
  default:
    return null;
  }
}

/** "Sun 3 January at 11:43 PM GMT+5:30". US parts name US time zones. */
function formatMoment(millis: number, timeZone: string): string | null {
  try {
    const parts = Object.fromEntries(new Intl.DateTimeFormat("en-US", {
      timeZone, weekday: "short", month: "long", day: "numeric",
      hour: "numeric", minute: "2-digit", timeZoneName: "short"})
      .formatToParts(new Date(millis))
      .map(({type, value}) => [type, value]));
    return `${parts.weekday} ${parts.day} ${parts.month} at ${parts.hour}:` +
      `${parts.minute} ${parts.dayPeriod} ${parts.timeZoneName}`;
  } catch {
    return null;
  }
}

/**
 * What a payment request says, in every lane. An offer doesn't hold a place,
 * so it never says a spot is kept for the guest. The platform sends it on the
 * organizer's behalf, and the money goes to the organizer, so it never says
 * the platform takes the payment. WhatsApp carries only a link: an approved
 * template's variables cannot hold an organizer's own multi-line text.
 * @param {object} input The offer's event, amount and how to pay.
 * @return {RenderedMessage} Email, and WhatsApp for a payment link.
 */
export function renderPaymentRequest(input: {
  name: string | null;
  organizerName: string | null;
  eventName: string;
  eventTime: string;
  payBy: string;
  amountMinor: number;
  currency: string;
  how: HowToPay;
}): RenderedMessage {
  const {how, eventName} = input;
  const firstName = leadFirstName(input.name);
  const organizer = input.organizerName ?? "The organizer";
  const amount = formatMinorAmount(input.amountMinor, input.currency);
  return {
    email: {
      subject: `Pay for your spot at ${eventName}`,
      text: [
        `Hi ${firstName},`,
        "",
        `${organizer} is offering you a spot at ${eventName} on ` +
          `${input.eventTime}.`,
        "",
        `Amount: ${amount}`,
        `Pay by: ${input.payBy}`,
        ...(how.kind === "link" ? [`Pay here: ${how.url}`] :
          ["How to pay:", how.text]),
        "",
        `You pay ${input.organizerName ?? "the organizer"} directly. Once ` +
          "you have paid, send them your payment reference so they can " +
          "confirm your spot.",
        "",
        `${BRAND.name} sends this request on ` +
          `${input.organizerName ? `behalf of ${input.organizerName}` :
            "the organizer's behalf"}. For questions about this payment, ` +
          "contact them directly.",
      ].join("\n"),
    },
    ...(how.kind === "link" ? {whatsapp: {
      template: "event_payment_request" as const,
      variables: {
        first_name: firstName,
        organizer_name: organizer,
        event_name: eventName,
        amount,
        pay_by: input.payBy,
        pay_link: how.url,
      },
    }} : {}),
  };
}

/**
 * paymentRequest: the subject is <offerId>:<generation>. When it is sent,
 * the offer must still be open and unpaid and its event still ahead. The
 * guest's address is the organizer's contact; a guest who opted out of this
 * organizer's WhatsApp gets no WhatsApp from it.
 */
export const paymentRequestMessage: MessageTypeDefinition = {
  type: "paymentRequest",
  lanes: ["email", "whatsapp"],
  async resolve({db, tx, context, now}) {
    const stop = (reason: string) => ({kind: "stop" as const, reason});
    const subject = parsePaymentRequestSubject(context.subjectId);
    if (!subject) return stop("subjectUnavailable");
    const stored = (await tx.get(db.collection("organizerEventOffers")
      .doc(subject.offerId))).data();
    let offer: EventOffer;
    try {
      offer = parseStoredEventOffer(stored, subject.offerId);
    } catch {
      return stop("subjectUnavailable");
    }
    if (offer.generation !== subject.generation ||
        offer.status !== "offered" || offer.expiresAtMillis <= now) {
      return stop("offerClosed");
    }
    const paid = offer.manualPayment.status;
    if (paid !== "none" && paid !== "rejected") return stop("alreadyPaid");
    const how = howToPay(offer.paymentSnapshot);
    const {currency, expectedAmountMinor} = offer.paymentSnapshot;
    if (how === null || currency === null || expectedAmountMinor === null) {
      return stop("nothingToRequest");
    }

    const [eventSnap, contactSnap, organizerSnap, channelSnap] =
      await Promise.all([
        tx.get(db.collection("events").doc(offer.eventId)),
        tx.get(db.collection("organizerContacts").doc(offer.contactId)),
        tx.get(db.collection("organizers").doc(offer.organizerId)),
        tx.get(db.collection("organizerContactChannelStates")
          .doc(organizerContactChannelStateId(offer.organizerId,
            offer.contactId))),
      ]);
    const event = eventSnap.data() as EventDocument | undefined;
    const contact = contactSnap.data() as
      OrganizerContactDocument | undefined;
    if (!event || event.organizerId !== offer.organizerId ||
        !contact || contact.organizerId !== offer.organizerId ||
        contact.identityState === "merged" ||
        contact.identityState === "ambiguous" ||
        (contact.linkedUid ?? null) !== context.uid) {
      return stop("subjectUnavailable");
    }
    const startsAt = timestampMillis(event.startTime) ?? 0;
    if (event.status === "cancelled" || startsAt <= now) {
      return stop("eventClosed");
    }
    const zone = event.eventTimezone ?? "";
    const eventName = event.name?.trim();
    const eventTime = zone ? formatMoment(startsAt, zone) : null;
    const payBy = zone ? formatMoment(offer.expiresAtMillis, zone) : null;
    if (!eventName || !eventTime || !payBy) return stop("eventIncomplete");

    if (contact.linkedUid && (await tx.get(db.collection("deletedUsers")
      .doc(contact.linkedUid))).exists) return stop("accountDeleted");
    const phone = contact.phoneE164 ?? null;
    const sender = {kind: "organizer" as const,
      organizerId: offer.organizerId};
    const [stopSnap, permissionSnap] = await Promise.all([
      phone ? tx.get(db.collection("organizerWhatsappEndpointStops")
        .doc(whatsappStopId(offer.organizerId, hashEndpoint(phone)))) : null,
      contact.linkedUid ? tx.get(contactPermissionRef(db, contact.linkedUid,
        sender)) : null,
    ]);
    const permission = readContactPermission(permissionSnap?.data(), sender);
    const channel = channelSnap.data() as
      OrganizerContactChannelStateDocument | undefined;
    // The host's own share honors the same choices (handoffPresentation).
    const optedOut = stopSnap?.exists === true ||
      contact.whatsappStatus === "optedOut" ||
      (permissionSnap?.exists === true && permission === null) ||
      contactPermissionStatus(permission, "whatsapp:eventOperations",
        phone) === "optedOut" ||
      channel?.adminSuppressed === true ||
      (channel?.suppressionStatus ?? "none") !== "none" ||
      (phone !== null && channel?.endpointHash !== undefined &&
        channel.endpointHash !== hashEndpoint(phone));
    const organizerName = organizerSnap.data()?.name;
    return {
      kind: "ready",
      content: renderPaymentRequest({
        name: contact.displayNameOverride?.trim() || contact.displayName,
        organizerName: typeof organizerName === "string" &&
          organizerName.trim() ? organizerName.trim().slice(0, 160) : null,
        eventName, eventTime, payBy, amountMinor: expectedAmountMinor,
        currency, how}),
      recipient: {email: contact.email ?? null,
        phoneE164: optedOut ? null : phone},
    };
  },
  async billedTo({db, context}) {
    const subject = parsePaymentRequestSubject(context.subjectId);
    if (!subject) return null;
    const offer = (await db.collection("organizerEventOffers")
      .doc(subject.offerId).get()).data();
    const organizerId: unknown = offer?.organizerId;
    const eventId: unknown = offer?.eventId;
    return typeof organizerId === "string" && organizerId ?
      {organizerId, eventId: typeof eventId === "string" && eventId ?
        eventId : null} : null;
  },
};
