import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import type {MessageType} from "../../../../platform/messaging/messageTypes";
import {sendMessage} from "../../../../platform/messaging/sendMessage";
import {notificationCopy} from "../../../../platform/push/notificationCopy";
import {organizerOwnerUserId} from "../../../../platform/access/organizerHosts";
import {readRecordIfAny} from
  "../../../../platform/records/checkedReads";
import {validateOrganizerDocument} from
  "../../../../platform/generated/validators/organizerDocument";

// The two things the Host app tells a person about their agents. A push
// carries no guest data, and a failed one never fails the agent's call: the
// Connected agents screen shows the same things.

export interface AgentNotices {
  /** To the member who connected it: something waits for their approval. */
  approvalAsked(params: {organizerId: string; memberUid: string;
    agentName: string}): Promise<void>;
  /** To the organizer's owner: an agent read unusually many people. */
  unusualReading(params: {organizerId: string; agentName: string;
    people: number}): Promise<void>;
}

async function push(recipient: () => Promise<string | null>,
  organizerId: string, type: MessageType,
  copy: {title: string; body: string}): Promise<void> {
  try {
    const uid = await recipient();
    if (!uid) return;
    await sendMessage(admin.firestore(), {type, uid, app: "host", content: {
      ...copy, type, organizerId, recipientUid: uid, appRole: "host"}});
  } catch (error) {
    logger.warn("An agent notice was not pushed.", {type,
      error: error instanceof Error ? error.message : String(error)});
  }
}

export const agentNotices: AgentNotices = {
  approvalAsked: ({organizerId, memberUid, agentName}) =>
    push(async () => memberUid, organizerId, "agentApprovalAsked",
      notificationCopy("agentApprovalAsked", {agentName})),
  unusualReading: ({organizerId, agentName, people}) =>
    push(async () => {
      const organizer = readRecordIfAny((await admin.firestore().collection("organizers")
        .doc(organizerId).get()),
      validateOrganizerDocument);
      return organizer ? organizerOwnerUserId(organizer) : null;
    }, organizerId, "agentUnusualReading",
    notificationCopy("agentUnusualReading", {agentName,
      people: String(people)})),
};
