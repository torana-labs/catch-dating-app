import {createHash} from "crypto";
import {
  applySeatPlan,
  assertReadySeatState,
  CanonicalSeatIdentity,
  PreparedSeatPlan,
  prepareSeatCommand,
  SeatCommand,
  SeatReceipt,
  SeatReservation,
  SeatResult,
  SeatTransaction,
} from "./seatAuthority";
import {applySeatBatch, prepareSeatBatch, PreparedSeatBatch,
  SeatBatchCommand, SeatBatchResult} from "./seatBatch";
import {
  deriveEventSeatPolicy,
  SeatAuthorityError,
  SeatCapacity,
  SeatLedger,
} from "../../events/eventSeatPolicy";
import {putEventSeatLedgerInTransaction} from
  "../../events/eventSeatLedgers";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateEventSeatLedgerDocument} from
  "../../../platform/generated/validators/eventSeatLedgerDocument";
import {validateEventSeatRequestReceiptDocument} from
  "../../../platform/generated/validators/eventSeatRequestReceiptDocument";
import {validateEventSeatReservationDocument} from
  "../../../platform/generated/validators/eventSeatReservationDocument";

const ledgerCollection = "eventSeatLedgers";
const reservationCollection = "eventSeatReservations";
const receiptCollection = "eventSeatRequestReceipts";

function id(eventId: string, key: string): string {
  return createHash("sha256").update(`${eventId}\u001f${key}`)
    .digest("hex");
}

/** The `eventSeatReservations` document id of one canonical identity. */
export function seatReservationDocId(eventId: string, key: string): string {
  return id(eventId, key);
}

/** One transaction-backed adapter; callers must not share it across tx runs. */
export class FirestoreSeatTransaction implements SeatTransaction {
  constructor(readonly db: FirebaseFirestore.Firestore,
    readonly tx: FirebaseFirestore.Transaction) {}

  async ledger(eventId: string): Promise<SeatLedger | null> {
    const snap = await this.tx.get(this.db.collection(ledgerCollection)
      .doc(eventId));
    return snap.exists ? readRecord(snap,
      validateEventSeatLedgerDocument) : null;
  }

  async reservation(eventId: string, canonicalKey: string):
    Promise<SeatReservation | null> {
    const snap = await this.tx.get(this.db.collection(reservationCollection)
      .doc(id(eventId, canonicalKey)));
    return snap.exists ? readRecord(snap,
      validateEventSeatReservationDocument) : null;
  }

  async receipt(eventId: string, requestId: string):
    Promise<SeatReceipt | null> {
    const snap = await this.tx.get(this.db.collection(receiptCollection)
      .doc(id(eventId, requestId)));
    return snap.exists ? readRecord(snap,
      validateEventSeatRequestReceiptDocument) : null;
  }

  putLedger(value: SeatLedger): void {
    putEventSeatLedgerInTransaction(this.tx, this.db, value);
  }

  putReservation(value: SeatReservation): void {
    this.tx.set(this.db.collection(reservationCollection)
      .doc(id(value.eventId, value.canonicalKey)), value);
  }

  createReceipt(value: SeatReceipt): void {
    this.tx.create(this.db.collection(receiptCollection)
      .doc(id(value.eventId, value.requestId)), value);
  }
}

/**
 * This must prove every known UID, verified phone, import, and CRM alias from
 * authoritative current records in this tx. Returning null fails closed.
 * The existing source model has no complete cross-source identity migration,
 * so this module intentionally provides no guessed default implementation.
 */
export interface SeatIdentityAuthority<Subject> {
  resolve(params: {db: FirebaseFirestore.Firestore;
    tx: FirebaseFirestore.Transaction; eventId: string;
    organizerId: string; subject: Subject}):
    Promise<CanonicalSeatIdentity | null>;
}

export interface FirestoreSeatPreparation {
  plan: PreparedSeatPlan;
  seatTransaction: FirestoreSeatTransaction;
  eventCapacity: SeatCapacity;
  eventCapacityRevision: number;
  eventPolicyHash: string;
  eventPolicyVersion: SeatLedger["policyVersion"];
}

/** Validate a retained seat in the caller's current transaction, with no
 * occupancy writes or artificial reserve/release receipt. Caller owns reads,
 * manager/guest authority and whether the event must still be active.
 */
export function assertCurrentReadySeatSnapshot(params: {
  event: unknown;
  eventId: string;
  organizerId: string;
  identity: CanonicalSeatIdentity;
  ledger: SeatLedger | null;
  reservation: SeatReservation | null;
  expectedActive?: boolean;
}): void {
  const {eventId, organizerId, identity, ledger, reservation} = params;
  const policy = deriveEventSeatPolicy(params.event);
  assertReadySeatState(eventId, identity, ledger, reservation);
  if (policy.organizerId !== organizerId || identity.revision < 1 ||
      ledger.revision < 1 ||
      ledger.capacity !== policy.capacity ||
      ledger.policyHash !== policy.policyHash ||
      ledger.policyVersion !== policy.policyVersion ||
      reservation && reservation.identityRevision !== identity.revision ||
      params.expectedActive !== undefined &&
        (reservation?.active === true) !== params.expectedActive) {
    throw new SeatAuthorityError("unavailable",
      "Current event, identity and reserved seat authority disagree.");
  }
}

/**
 * Read-only preparation. The caller reads event, payment, offer, admission,
 * and any other authority in this SAME tx; only then calls applyFirestoreSeat.
 * A missing or unreconciled ledger and an absent identity resolver deny writes.
 */
export async function prepareFirestoreSeat<Subject>(params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  command: SeatCommand<Subject>;
  identityAuthority?: SeatIdentityAuthority<Subject>;
}): Promise<FirestoreSeatPreparation> {
  const {db, tx, command, identityAuthority} = params;
  if (!identityAuthority) {
    throw new SeatAuthorityError("unavailable",
      "Canonical seat identity authority is not installed.");
  }
  const eventSnap = await tx.get(db.collection("events").doc(command.eventId));
  const event = deriveEventSeatPolicy(eventSnap.data());
  if (command.operation === "reserve" && event.status !== "active") {
    throw new SeatAuthorityError("unavailable",
      "Event is not open for a new seat.");
  }
  const seatTransaction = new FirestoreSeatTransaction(db, tx);
  const ledger = await seatTransaction.ledger(command.eventId);
  if (!ledger || ledger.capacity !== event.capacity ||
      ledger.policyHash !== event.policyHash ||
      ledger.policyVersion !== event.policyVersion ||
      ledger.state !== "ready" || ledger.migrationRevision < 1) {
    throw new SeatAuthorityError("unavailable",
      "Event seat ledger needs migration or policy reconciliation.");
  }
  const plan = await prepareSeatCommand({tx: seatTransaction, command,
    resolveIdentity: async (subject) => {
      const resolved = await identityAuthority.resolve({db, tx,
        eventId: command.eventId, organizerId: event.organizerId, subject});
      if (!resolved) {
        throw new SeatAuthorityError("unavailable",
          "Canonical attendee identity is unresolved or ambiguous.");
      }
      return resolved;
    }});
  return {plan, seatTransaction, eventCapacity: event.capacity,
    eventCapacityRevision: ledger.capacityRevision,
    eventPolicyHash: event.policyHash,
    eventPolicyVersion: event.policyVersion};
}

/** Stages seat writes; the caller stages its booking/admission writes next. */
export function applyFirestoreSeat(prepared: FirestoreSeatPreparation):
  SeatResult {
  return applySeatPlan(prepared.seatTransaction, prepared.plan);
}

export interface FirestoreSeatBatchPreparation {
  plan: PreparedSeatBatch;
  seatTransaction: FirestoreSeatTransaction;
  eventCapacity: SeatCapacity;
  eventPolicyHash: string;
}

/**
 * The caller completes manager, cancellation, waitlist and payment reads in
 * this same Firestore transaction before applying. No writer is activated.
 */
export async function prepareFirestoreSeatBatch<Subject>(params: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  command: SeatBatchCommand<Subject>;
  identityAuthority?: SeatIdentityAuthority<Subject>;
}): Promise<FirestoreSeatBatchPreparation> {
  const {db, tx, command, identityAuthority} = params;
  if (!identityAuthority) {
    throw new SeatAuthorityError("unavailable",
      "Canonical seat identity authority is not installed.");
  }
  const eventSnap = await tx.get(db.collection("events").doc(command.eventId));
  const event = deriveEventSeatPolicy(eventSnap.data());
  if (event.status !== "active" &&
      command.operations.some((row) => row.operation === "reserve")) {
    throw new SeatAuthorityError("unavailable",
      "Event is not open for a new seat.");
  }
  const seatTransaction = new FirestoreSeatTransaction(db, tx);
  const plan = await prepareSeatBatch({tx: seatTransaction, command,
    validateLedger: (ledger) => {
      if (ledger.capacity !== event.capacity ||
          ledger.policyHash !== event.policyHash ||
          ledger.policyVersion !== event.policyVersion) {
        throw new SeatAuthorityError("unavailable",
          "Event seat ledger needs policy reconciliation.");
      }
    },
    resolveIdentity: async (subject) => {
      const resolved = await identityAuthority.resolve({db, tx,
        eventId: command.eventId, organizerId: event.organizerId, subject});
      if (!resolved) {
        throw new SeatAuthorityError("unavailable",
          "Canonical attendee identity is unresolved or ambiguous.");
      }
      return resolved;
    }});
  return {plan, seatTransaction, eventCapacity: event.capacity,
    eventPolicyHash: event.policyHash};
}

export function applyFirestoreSeatBatch(
  prepared: FirestoreSeatBatchPreparation): SeatBatchResult {
  return applySeatBatch(prepared.seatTransaction, prepared.plan);
}
