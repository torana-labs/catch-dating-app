import {currencyForCountry} from "../../../platform/locations/marketConfig";
import {isTransferPayee, transferQrPayload, type TransferRail} from
  "../../../platform/payments/paymentsCatalog";
import {paymentsCatalog} from "../../../platform/generated/paymentsCatalog";
import type {ManageEventOfferCheckoutCallableResponse as Response} from
  "../../../platform/generated/manageEventOfferCheckoutCallableResponse";
import {parseCollectionMethods} from
  "../../formats/eventSetupDefaults/collectionMethods";

export type TransferDetails =
  NonNullable<NonNullable<Response["grant"]>["transfer"]>;

/**
 * How a guest pays an offer straight to the organizer: the organizer's own
 * address on their country's transfer method, with a QR for the amount where
 * the method has one, and the instructions frozen in the offer. The address
 * is read as it is now, so a guest never pays an account the organizer has
 * replaced. Null when the organizer gave neither.
 *
 * This only says how to pay. The organizer still confirms what arrived.
 */
export async function readTransferDetails(params: {
  db: FirebaseFirestore.Firestore;
  organizerId: string; organizerName: string; eventName: string;
  amountMinor: number; currency: string; instructions: string | null;
}): Promise<TransferDetails | null> {
  const {db, organizerName, amountMinor, currency} = params;
  const instructions = params.instructions?.trim() || null;
  const address = await organizerAddress(db, params.organizerId, currency);
  if (!address) {
    return instructions === null ? null : {method: null, payee: null,
      payeeName: organizerName, qrText: null, reference: null, instructions};
  }
  const {rail, payee} = address;
  const entry = paymentsCatalog.transferRails[rail];
  return {
    method: entry.label,
    // An organizer's own QR is a picture to scan, never text to read out.
    payee: entry.qr.kind === "uploaded" ? null :
      {label: entry.payee.label, value: payee},
    payeeName: organizerName,
    qrText: transferQrPayload(rail, {payee, payeeName: organizerName,
      amountMinor, currency, note: params.eventName}),
    // The catalog's other hint tells a host where the guest finds it.
    reference: {label: entry.reference.label,
      hint: entry.reference.guestHint},
    instructions,
  };
}

async function organizerAddress(db: FirebaseFirestore.Firestore,
  organizerId: string, currency: string) {
  const snap = await db.collection("organizerEventSetupDefaults")
    .doc(organizerId).get();
  const preferences = snap.data()?.preferences as
    {collectionMethods?: unknown} | undefined;
  const transfer = parseCollectionMethods(preferences?.collectionMethods)
    ?.localTransfer;
  return transfer?.enabled && transfer.payee !== null ?
    addressOn(transfer.rail, transfer.payee, currency) : null;
}

/** The saved address when its method exists and takes the offer's money. */
function addressOn(rail: string | null, payee: string, currency: string):
  {rail: TransferRail; payee: string} | null {
  if (rail === null || !Object.hasOwn(paymentsCatalog.transferRails, rail)) {
    return null;
  }
  const known = rail as TransferRail;
  const countries: readonly string[] =
    paymentsCatalog.transferRails[known].countries;
  return isTransferPayee(known, payee) && countries.some((country) =>
    currencyForCountry(country) === currency) ? {rail: known, payee} : null;
}

/** Whether guests can pay the organizer's own address in this currency. */
export async function organizerHasTransferAddress(
  db: FirebaseFirestore.Firestore, organizerId: string, currency: string,
): Promise<boolean> {
  return await organizerAddress(db, organizerId, currency) !== null;
}
