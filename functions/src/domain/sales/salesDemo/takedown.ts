import {createHash} from "node:crypto";
import type {Blueprint, Invitation} from "./model";
import {requireDoc} from "../../../platform/callables/validation";

const BLUEPRINTS = "salesDemoBlueprints";
const INVITATIONS = "salesDemoInvitations";
const ACCOUNTS = "organizerSalesAccounts";
const DECISIONS = "salesSuppressionDecisions";
/** Bounds that keep the sweep inside one transaction's 500 writes. */
const MAX_BLUEPRINTS = 40;
const MAX_INVITATIONS_PER_BLUEPRINT = 10;

export interface SalesTakedownSweep {
  /** Whether any Sales record changes. */
  changes: boolean;
  accountSuppressed: boolean;
  blueprintsWithdrawn: number;
  invitationsRevoked: number;
  /** Applies the writes; call after every read in the transaction. */
  apply: () => void;
}

/**
 * Everything Sales holds for an organizer whose page a takedown suspends,
 * switched off in the caller's transaction: the Sales account is
 * suppressed (with its decision record), so outreach, drafting and new
 * demos refuse it; every live blueprint is withdrawn; every live pitch
 * link is revoked. Reads all come first; nothing is deleted, so a later
 * owner decision can still see what was there.
 */
export async function prepareSalesTakedown(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  input: {organizerId: string; takedownRequestId: string; actorUid: string;
    now: Date},
): Promise<SalesTakedownSweep> {
  const now = input.now.toISOString();
  const accountRef = db.collection(ACCOUNTS).doc(input.organizerId);
  const [accountSnap, blueprintSnap] = await Promise.all([
    tx.get(accountRef),
    tx.get(db.collection(BLUEPRINTS)
      .where("organizerId", "==", input.organizerId).limit(MAX_BLUEPRINTS)),
  ]);
  const blueprints = blueprintSnap.docs.map((doc) => requireDoc<Blueprint>(doc,
    "Blueprint"));
  const invitationSnaps = await Promise.all(blueprints.map((blueprint) =>
    tx.get(db.collection(INVITATIONS)
      .where("blueprintId", "==", blueprint.blueprintId)
      .where("revoked", "==", false).limit(MAX_INVITATIONS_PER_BLUEPRINT))));
  const live = blueprints.filter((blueprint) =>
    blueprint.state !== "withdrawn");
  const invitations = invitationSnaps.flatMap((snap) =>
    snap.docs.map((doc) => requireDoc<Invitation>(doc,
      "Invitation")));
  const account = accountSnap.data();
  const suppress = Boolean(account &&
    account.suppressionStatus !== "suppressed");
  const reason = "Organizer page taken down by listing request " +
    `${input.takedownRequestId}.`;
  return {
    changes: suppress || live.length > 0 || invitations.length > 0,
    accountSuppressed: suppress,
    blueprintsWithdrawn: live.length,
    invitationsRevoked: invitations.length,
    apply: () => {
      if (suppress && account) {
        const revision = Number(account.revision) + 1;
        tx.update(accountRef, {suppressionStatus: "suppressed",
          suppressionReason: reason, suppressionAt: now,
          suppressionBy: input.actorUid, revision, updatedAt: now,
          updatedBy: input.actorUid});
        const decisionId = "suppression-takedown-" + createHash("sha256")
          .update(`${input.organizerId}\u0000${input.takedownRequestId}`)
          .digest("hex").slice(0, 40);
        tx.set(db.collection(DECISIONS).doc(decisionId), {schemaVersion: 1,
          classification: "sales_private", decisionId, targetType: "account",
          organizerId: input.organizerId, contactId: null,
          previousStatus: account.suppressionStatus, status: "suppressed",
          reason, actorUid: input.actorUid, recordedAt: now,
          accountRevision: revision});
      }
      for (const blueprint of live) {
        tx.update(db.collection(BLUEPRINTS).doc(blueprint.blueprintId), {
          state: "withdrawn", revision: blueprint.revision + 1,
          updatedAt: now, updatedByUid: input.actorUid});
      }
      for (const invitation of invitations) {
        tx.update(db.collection(INVITATIONS).doc(invitation.invitationId), {
          revoked: true, revision: invitation.revision + 1, revokedAt: now,
          revokedByUid: input.actorUid});
      }
    },
  };
}
