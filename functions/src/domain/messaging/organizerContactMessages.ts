import type {ValidateFunction} from "ajv";
import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {momentFromDocument} from "./moments/momentDocuments";
import {momentPushCopy} from "./moments/momentPushCopy";
import {organizerManagers} from "../../platform/callables/policies";
import {requireAuth} from "../../platform/access/auth";
import {callableWithLimits} from "../../platform/callables/callable";
import type {OrganizerMomentSendDocument, OrganizerPostDocument} from "../../platform/generated/firestoreAdminTypes";
import type {ListOrganizerContactMessagesCallablePayload} from
  "../../platform/generated/listOrganizerContactMessagesCallablePayload";
import type {ListOrganizerContactMessagesCallableResponse} from
  "../../platform/generated/listOrganizerContactMessagesCallableResponse";
import {validateListOrganizerContactMessagesCallablePayload} from
  "../../platform/generated/validators/listOrganizerContactMessagesInput";
import {requireOrganizerManager} from "../../platform/access/organizerManagerAuthority";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {organizerFollowerReceiptId} from "./organizerPostDelivery";
import {isUnknownWhatsappSender} from "./unknownWhatsappSender";
import {type Stored, readRecord, readRecordIfAny, readRecords} from
  "../../platform/records/checkedReads";
import {validateOrganizerBroadcastSummaryDocument} from
  "../../platform/generated/validators/organizerBroadcastSummaryDocument";
import {validateOrganizerCampaignRecipientDocument} from
  "../../platform/generated/validators/organizerCampaignRecipientDocument";
import {validateOrganizerContactDocument} from
  "../../platform/generated/validators/organizerContactDocument";
import {validateOrganizerMomentSendDocument} from
  "../../platform/generated/validators/organizerMomentSendDocument";
import {validateOrganizerPostDocument} from
  "../../platform/generated/validators/organizerPostDocument";
import {validateEventBroadcastDocument} from
  "../../platform/generated/validators/eventBroadcastDocument";
import {validateOrganizerCampaignDocument} from
  "../../platform/generated/validators/organizerCampaignDocument";
import {validateOrganizerPostDeliveryRecipientDocument} from
  "../../platform/generated/validators/organizerPostDeliveryRecipientDocument";
import {validateOrganizerMomentDocument} from
  "../../platform/generated/validators/organizerMomentDocument";

const maxMessages = 200;
const maxPerSource = 100;
const maxPosts = 50;

type Firestore = FirebaseFirestore.Firestore;
type Message =
  ListOrganizerContactMessagesCallableResponse["messages"][number];
type Source = {messages: Message[]; truncated: boolean};

interface ContactMessagesDeps {
  firestore: () => Firestore;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: ContactMessagesDeps = {
  firestore: () => admin.firestore(), checkRateLimit,
};

/**
 * What one person was sent with others, or automatically. Every row comes
 * from a record of a send that included them; words that were never kept are
 * null, never guessed.
 */
export async function listOrganizerContactMessagesHandler(
  request: CallableRequest<unknown>,
  deps: ContactMessagesDeps = defaultDeps
): Promise<ListOrganizerContactMessagesCallableResponse> {
  const actorUid = requireAuth(request);
  const data =
    validateCallableWithAjv<ListOrganizerContactMessagesCallablePayload>(
      request, validateListOrganizerContactMessagesCallablePayload
    );
  const {organizerId} = data;
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "listOrganizerContactMessages",
    {maxRequests: 60, windowMs: 60 * 1000});
  await requireOrganizerManager({db, organizerId, actorUid, need: "messages"});
  const person = await resolvePerson(db, data);
  const {contactId, uid} = person;
  const none = async (): Promise<Source> =>
    ({messages: [], truncated: false});
  const settled = await Promise.allSettled([
    contactId ? eventUpdates(db, organizerId, contactId) : none(),
    contactId ? campaigns(db, organizerId, contactId) : none(),
    uid ? followerUpdates(db, organizerId, uid) : none(),
    ...[contactId && `contact:${contactId}`, uid && `uid:${uid}`]
      .filter((key): key is string => Boolean(key))
      .map((key) => automaticMessages(db, organizerId, key)),
  ]);
  const sources = settled.map((result) => {
    if (result.status === "fulfilled") return result.value;
    logger.warn("A source of a person's group messages was unavailable.", {
      organizerId,
      code: result.reason instanceof Error ? result.reason.name : "unknown",
    });
    return {messages: [], truncated: true};
  });
  const byId = new Map<string, Message>();
  for (const message of sources.flatMap((source) => source.messages)) {
    // A follower update can reach one person in the app and on WhatsApp.
    // The app's own receipt is read last and stands for both.
    byId.set(message.messageId, message);
  }
  const newestFirst = [...byId.values()].sort((a, b) =>
    b.sentAtMillis - a.sentAtMillis || a.messageId.localeCompare(b.messageId));
  return {
    organizerId,
    messages: newestFirst.slice(0, maxMessages).reverse(),
    partial: newestFirst.length > maxMessages ||
      sources.some((source) => source.truncated),
  };
}

/** The contact and app account behind a conversation, in this organizer. */
async function resolvePerson(
  db: Firestore,
  data: ListOrganizerContactMessagesCallablePayload
): Promise<{contactId: string | null; uid: string | null}> {
  // Nobody was sent anything under a number we cannot put a name to.
  if (data.contactId && isUnknownWhatsappSender(data.contactId)) {
    return {contactId: null, uid: null};
  }
  const contacts = db.collection("organizerContacts");
  if (data.contactId) {
    const read = async (id: string) => {
      const snapshot = await contacts.doc(id).get();
      const contact = readRecordIfAny(snapshot,
        validateOrganizerContactDocument);
      return contact?.organizerId === data.organizerId &&
        contact.deletedAt === null ? contact : null;
    };
    let contactId = data.contactId;
    let contact = await read(contactId);
    if (contact?.mergedIntoContactId) {
      contactId = contact.mergedIntoContactId;
      contact = await read(contactId);
    }
    if (!contact) {
      throw new HttpsError("not-found", "This person was not found.");
    }
    return {contactId, uid: contact.linkedUid ?? null};
  }
  const uid = data.linkedUid!;
  const linked = await contacts
    .where("organizerId", "==", data.organizerId)
    .where("linkedUid", "==", uid)
    .limit(5)
    .get();
  const contact = linked.docs.find((document) => {
    const value = readRecord(document, validateOrganizerContactDocument);
    return value.deletedAt === null && value.identityState !== "merged";
  });
  return {contactId: contact?.id ?? null, uid};
}

/** Reads documents by id into a map; none asked for reads nothing. */
async function readAll<T>(
  db: Firestore,
  refs: FirebaseFirestore.DocumentReference[],
  validate: ValidateFunction<T>
): Promise<Map<string, Stored<T>>> {
  if (refs.length === 0) return new Map();
  const snapshots = await db.getAll(...refs);
  return new Map(readRecords(
    snapshots.filter((snapshot) => snapshot.exists), validate)
    .map(({snap, data}) => [snap.id, data]));
}

async function eventUpdates(
  db: Firestore, organizerId: string, contactId: string
): Promise<Source> {
  const snapshot = await db.collection("organizerBroadcastSummaries")
    .where("organizerId", "==", organizerId)
    .where("recipientContactIds", "array-contains", contactId)
    .orderBy("sentAt", "desc")
    .limit(maxPerSource + 1)
    .get();
  const summaries = readRecords(snapshot.docs.slice(0, maxPerSource),
    validateOrganizerBroadcastSummaryDocument)
    .map(({data: record}) => record);
  const broadcasts = await readAll(db,
    summaries.map(
      (summary) => db.collection("eventBroadcasts").doc(summary.broadcastId)),
    validateEventBroadcastDocument);
  return {
    truncated: snapshot.docs.length > maxPerSource,
    messages: summaries.map((summary) => ({
      messageId: `eventUpdate:${summary.broadcastId}`,
      kind: "eventUpdate",
      channel: "app",
      name: words(summary.eventName, 200),
      text: words(broadcasts.get(summary.broadcastId)?.body, 1000),
      recipientCount: summary.recipientCount,
      delivery: summary.recipientDeliveryStates[contactId] === "available" ?
        "sent" : "failed",
      sentAtMillis: summary.sentAt.toMillis(),
    })),
  };
}

async function campaigns(
  db: Firestore, organizerId: string, contactId: string
): Promise<Source> {
  const snapshot = await db.collection("organizerCampaignRecipients")
    .where("organizerId", "==", organizerId)
    .where("contactId", "==", contactId)
    .orderBy("createdAt", "desc")
    .orderBy(admin.firestore.FieldPath.documentId(), "desc")
    .limit(maxPerSource + 1)
    .get();
  const recipients = readRecords(snapshot.docs.slice(0, maxPerSource),
    validateOrganizerCampaignRecipientDocument)
    .map(({data: record}) => record)
    // Still waiting, or held back: nothing went out.
    .filter(({status}) =>
      !["pending", "sending", "suppressed"].includes(status));
  const found = await readAll(db,
    [...new Set(recipients.map((recipient) => recipient.campaignId))]
      .map((id) => db.collection("organizerCampaigns").doc(id)),
    validateOrganizerCampaignDocument);
  const postIds = [...found.values()].map((campaign) =>
    campaign.organizerPostId).filter((id): id is string => Boolean(id));
  const posts = await readAll(db,
    [...new Set(postIds)]
      .map((id) => postsOf(db, organizerId).doc(id)),
    validateOrganizerPostDocument);
  const messages = recipients.flatMap((recipient): Message[] => {
    const campaign = found.get(recipient.campaignId);
    if (!campaign || campaign.organizerId !== organizerId) return [];
    const postId = campaign.organizerPostId;
    return [{
      messageId: postId ? `followerUpdate:${postId}` :
        `campaign:${recipient.campaignId}`,
      kind: postId ? "followerUpdate" : "campaign",
      channel: "whatsapp",
      name: postId ? null : words(campaign.name, 200),
      text: postId ? postWords(posts.get(postId)) : null,
      recipientCount: campaign.audienceCounts.reachable,
      delivery: recipient.status === "failed" ? "failed" : "sent",
      sentAtMillis: (recipient.sentAt ?? recipient.createdAt).toMillis(),
    }];
  });
  return {messages, truncated: snapshot.docs.length > maxPerSource};
}

async function followerUpdates(
  db: Firestore, organizerId: string, uid: string
): Promise<Source> {
  const snapshot = await postsOf(db, organizerId)
    .orderBy("createdAt", "desc").limit(maxPosts + 1).get();
  const posts = snapshot.docs.slice(0, maxPosts);
  // Receipts are named by the update and the follower, so no query over
  // other people's receipts is needed.
  const receipts = await readAll(db,
    posts.map((post) => db.collection("organizerPostDeliveryRecipients")
      .doc(organizerFollowerReceiptId(post.id, uid))),
    validateOrganizerPostDeliveryRecipientDocument);
  const messages = readRecords(posts,
    validateOrganizerPostDocument).flatMap(({snap: document, data: record}): Message[] => {
    const receipt = receipts.get(organizerFollowerReceiptId(document.id, uid));
    if (!receipt || receipt.organizerId !== organizerId || receipt.excluded) {
      return [];
    }
    return [{
      messageId: `followerUpdate:${document.id}`,
      kind: "followerUpdate",
      channel: "app",
      name: null,
      text: postWords(record),
      recipientCount: null,
      delivery: receipt.activityStatus === "failed" ? "failed" : "sent",
      sentAtMillis: receipt.createdAt.toMillis(),
    }];
  });
  return {messages, truncated: snapshot.docs.length > maxPosts};
}

/** Reminders and automations sent to one stable recipient key. */
async function automaticMessages(
  db: Firestore, organizerId: string, recipientKey: string
): Promise<Source> {
  const snapshot = await db.collection("organizerMomentSends")
    .where("recipientKey", "==", recipientKey)
    .orderBy("dayKey", "desc")
    .limit(maxPerSource + 1)
    .get();
  const sends = readRecords(snapshot.docs.slice(0, maxPerSource),
    validateOrganizerMomentSendDocument)
    .map(({snap: document, data: record}) => ({
      id: document.id, data: record,
    }))
    .filter(({data}) => data.decision === "sent" &&
      data.actionKind !== "staffAttention");
  const documents = await readAll(db,
    [...new Set(sends.map(({data}) => data.momentId))]
      .map((id) => db.collection("organizerMoments").doc(id)),
    validateOrganizerMomentDocument);
  // One account can be a guest of many organizers: keep only this one's.
  const moments = new Map((await Promise.all([...documents].map(
    async ([id, document]) => {
      const moment = momentFromDocument(document);
      if (!moment || moment.action.kind === "staffAttention") return null;
      if (moment.scope.kind === "organizer") {
        return moment.scope.organizerId === organizerId ?
          [id, {moment, text: null}] as const : null;
      }
      if (moment.scope.kind !== "event") return null;
      const event = (await db.collection("events").doc(moment.scope.eventId)
        .get()).data();
      if (event?.organizerId !== organizerId) return null;
      const text = moment.action.kind === "push" ?
        words((await momentPushCopy(db, moment)).body, 1000) : null;
      return [id, {moment, text}] as const;
    }))).filter((entry) => entry !== null));
  const messages = sends.flatMap(({id, data}): Message[] => {
    const found = moments.get(data.momentId);
    if (!found) return [];
    const {moment, text} = found;
    return [{
      messageId: `automatic:${id}`,
      kind: "automatic",
      channel: moment.action.kind === "push" ? "app" : "whatsapp",
      name: words(moment.name, 200),
      text,
      recipientCount: null,
      delivery: automaticDelivery(data.deliveryState ?? null),
      sentAtMillis: data.createdAtMillis,
    }];
  });
  return {messages, truncated: snapshot.docs.length > maxPerSource};
}

function automaticDelivery(
  state: NonNullable<OrganizerMomentSendDocument["deliveryState"]> | null
): Message["delivery"] {
  if (state === "unknown") return "unconfirmed";
  return state === "failed" || state === "revoked" ||
    state === "notDispatched" ? "failed" : "sent";
}

function postsOf(db: Firestore, organizerId: string) {
  return db.collection("organizers").doc(organizerId).collection("posts");
}

/** A removed update was sent, but its words are no longer shown. */
function postWords(post: OrganizerPostDocument | undefined): string | null {
  return post?.status === "active" ? words(post.text, 1000) : null;
}

function words(value: string | null | undefined, max: number): string | null {
  return value?.trim().slice(0, max) || null;
}

export const listOrganizerContactMessages = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "listOrganizerContactMessages",
    policy: organizerManagers,
    input: validateListOrganizerContactMessagesCallablePayload,
    handler: (request) => listOrganizerContactMessagesHandler(request),
  },
);
