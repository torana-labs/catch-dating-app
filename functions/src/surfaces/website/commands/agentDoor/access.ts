import * as admin from "firebase-admin";
import type {AccessGrant} from "../../../../platform/agentAccess/oauth";
import {organizerPageOff} from "../../../../domain/organizers/pageStatus";
import type {OrganizerDocument} from
  "../../../../platform/generated/firestoreAdminTypes";
import {isOrganizerManager} from "../../../../platform/access/organizerHosts";
import {agentScopeAllowed} from
  "../../../../platform/access/organizerPermissions";
import {agentSubject, type AgentSubject} from "./door";
import {AgentDoorRefusal} from "./refusal";
import {readRecordIfAny} from
  "../../../../platform/records/checkedReads";
import {validateOrganizerDocument} from
  "../../../../platform/generated/validators/organizerDocument";

// Who a connected agent may act as right now, checked before every call and
// before every approval: a revoked connection, a member who left the team, a
// suspended account and a suspended organizer all stop it at once, before
// revocation.ts has cleaned up the tokens.

/** The account behind a connection, as Firebase sees it now. */
export interface MemberAccount {
  phone: string | null;
  disabled: boolean;
}

export type AccountOf = (uid: string) => Promise<MemberAccount>;

export const accountOf: AccountOf = async (uid) => {
  const user = await admin.auth().getUser(uid);
  return {phone: user.phoneNumber ?? null, disabled: user.disabled};
};

/** Refuses unless the member still manages an organizer that isn't off. */
export async function requireLiveOrganizer(db: FirebaseFirestore.Firestore,
  organizerId: string, memberUid: string): Promise<OrganizerDocument> {
  const organizer = readRecordIfAny((await db.collection("organizers").doc(organizerId).get()),
    validateOrganizerDocument);
  if (!organizer || !isOrganizerManager(organizer, memberUid)) {
    throw new AgentDoorRefusal("The team member who connected this agent " +
      "no longer manages this organizer.");
  }
  if (organizer.archived === true || organizer.status === "archived") {
    throw new AgentDoorRefusal("This organizer is archived.");
  }
  if (organizerPageOff(organizer)) {
    throw new AgentDoorRefusal(
      "This organizer is suspended, so agents can't use it.");
  }
  return organizer;
}

/** The connected member as they are now, or a refusal. */
export async function requireLiveMember(params: {
  db: FirebaseFirestore.Firestore;
  accountOf: AccountOf;
  grant: AccessGrant;
  current: () => Promise<AccessGrant | null>;
}): Promise<{subject: AgentSubject; phone: string}> {
  const subject = agentSubject(params.grant.subject);
  const live = await params.current();
  const now = live ? agentSubject(live.subject) : null;
  if (!subject || !live || live.familyId !== params.grant.familyId ||
      now?.memberUid !== subject.memberUid ||
      now.organizerId !== subject.organizerId) {
    throw new AgentDoorRefusal("This connection was disconnected.");
  }
  if (now.scope !== subject.scope) {
    throw new AgentDoorRefusal(
      "What this agent may do has just changed. Try again.");
  }
  const organizer = await requireLiveOrganizer(params.db,
    subject.organizerId, subject.memberUid);
  const account = await params.accountOf(subject.memberUid);
  if (account.disabled) {
    throw new AgentDoorRefusal(
      "The team member who connected this agent can't use their account.");
  }
  if (!account.phone) {
    throw new AgentDoorRefusal(
      "The team member who connected this agent has no verified phone.");
  }
  // What the owner has since turned off for the member is off for the agent.
  const scope = subject.scope.split(" ").filter((item) =>
    agentScopeAllowed(organizer, subject.memberUid, item)).join(" ");
  return {subject: {...subject, scope}, phone: account.phone};
}
