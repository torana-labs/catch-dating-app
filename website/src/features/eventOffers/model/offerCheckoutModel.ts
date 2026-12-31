import {canPay} from "../../../shared/payments/nextAction";
import {formatMinorAmount} from "@content/markets/money";
import {paymentCurrencyCode} from "../../../shared/payments/currency";
import {record, integer, matches, keys, policy, validEventPayment, codePointLength} from "../../../shared/payments/eventPaymentValidation";
import {eventOfferCopy, offerPaymentCopy} from "../../../content/eventOffer";
import type {EventOfferCheckoutResponse as Response} from "../../../shared/firebase/firebase";
export type OfferGrant = NonNullable<Response["grant"]>;
export type OfferTransfer = NonNullable<OfferGrant["transfer"]>;
export type OfferPayment = NonNullable<Response["payment"]>;

export const paymentCopy = (payment: OfferPayment) =>
  offerPaymentCopy(payment.status, canPay(payment), payment.cancellationReason);
/** An offer amount in its own currency's minor units, as guests read it. */
export function formatOfferAmount(amountMinor: number, currency: string) {
  return formatMinorAmount(amountMinor, currency);
}
export function assertOfferResponse(value: unknown): Response {
  const invalid = () => {throw new Error(eventOfferCopy.responseError);};
  if (!record(value) || !keys(value, ["grant", "payment", "serverTimeMillis", ...(value.admission ? ["admission"] : [])]) ||
      !integer(value.serverTimeMillis) || value.grant && value.payment) return invalid();
  const grant = value.grant;
  if (grant !== null && (!record(grant) || !keys(grant, ["grantId", "eventName", "eventId",
    "startTimeMillis", "amountPaise", "currency", "expiresAtMillis", "cancellationPolicy",
    ...(grant.freeAdmission ? ["freeAdmission"] : []), ...(grant.transfer ? ["transfer"] : []),
    ...["organizerName", "locationName"].filter((key) => key in grant)]) ||
    grant.organizerName !== undefined && !text(grant.organizerName, 200) ||
    grant.locationName !== undefined && !text(grant.locationName, 240) ||
    grant.transfer !== undefined && (!grant.amountPaise || !validTransfer(grant.transfer)) ||
    !matches(grant.grantId, /^[a-f0-9]{64}$/u) ||
    !matches(grant.eventId, /^[A-Za-z0-9_:-]{1,180}$/u) ||
    typeof grant.eventName !== "string" || !grant.eventName || codePointLength(grant.eventName) > 200 ||
    !integer(grant.startTimeMillis) || !integer(grant.expiresAtMillis) ||
    !integer(grant.amountPaise, 0) || grant.amountPaise > 100_000_000 ||
    grant.amountPaise > 0 && grant.amountPaise < 100 ||
    !policy(grant.cancellationPolicy) ||
    (grant.cancellationPolicy as OfferGrant["cancellationPolicy"]).eventStartsAtMillis !== grant.startTimeMillis ||
    !paymentCurrencyCode(grant.currency))) return invalid();
  if (record(grant)) {
    const free = grant.freeAdmission;
    if (grant.amountPaise === 0 ? !record(free) ||
        !keys(free, ["expectedOfferGeneration", "expectedOfferRevision", "expectedLedgerRevision"]) ||
        !Object.values(free).every((revision) => integer(revision)) :
        free !== undefined) return invalid();
  }
  const admission = value.admission;
  if (admission !== undefined && (!record(admission) || value.grant || value.payment ||
      !keys(admission, ["eventId", "attendeeId"]) ||
      !matches(admission.eventId, /^[A-Za-z0-9_:-]{1,180}$/u) ||
      !matches(admission.attendeeId, /^[A-Za-z0-9_:-]{1,180}$/u))) return invalid();
  const payment = value.payment;
  const paymentEventId = record(payment) ? payment.eventId : undefined;
  if (paymentEventId !== undefined && !matches(paymentEventId, /^[A-Za-z0-9_:-]{1,180}$/u)) return invalid();
  if (!validEventPayment(payment, "ep", paymentEventId === undefined ? [] : ["eventId"])) return invalid();
  return value as unknown as Response;
}

const text = (value: unknown, max: number): value is string =>
  typeof value === "string" && value.length > 0 && codePointLength(value) <= max;
const pair = (value: unknown, names: [string, number][]) => value === null || record(value) &&
  keys(value, names.map(([name]) => name)) && names.every(([name, max]) => text(value[name], max));

/** Where to pay the organizer directly: an address, a QR or instructions, at least one of them. */
function validTransfer(value: unknown) {
  return record(value) && keys(value, ["method", "payee", "payeeName", "qrText", "reference", "instructions"]) &&
    (value.method === null || text(value.method, 40)) && text(value.payeeName, 200) &&
    pair(value.payee, [["label", 40], ["value", 256]]) &&
    pair(value.reference, [["label", 40], ["hint", 120]]) &&
    (value.qrText === null || text(value.qrText, 2048)) &&
    (value.instructions === null || text(value.instructions, 1000)) &&
    [value.payee, value.qrText, value.instructions].some((way) => way !== null);
}
