import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import type {EventDocument, OrganizerApplicationDocument, OrganizerFormDocument,
  OrganizerFormVersionDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {BalanceOrganizerApplicationsCallablePayload} from
  "../../platform/generated/balanceOrganizerApplicationsCallablePayload";
import type {BalanceOrganizerApplicationsCallableResponse} from
  "../../platform/generated/balanceOrganizerApplicationsCallableResponse";
import {validateBalanceOrganizerApplicationsCallablePayload} from
  "../../platform/generated/validators/balanceOrganizerApplicationsInput";
import {requireAuth} from "../../platform/access/auth";
import {requireOrganizerManager} from
  "../../platform/access/organizerManagerAuthority";
import {callableWithLimits} from "../../platform/callables/callable";
import {organizerManagers} from "../../platform/callables/policies";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {applicationPileField} from "./applicationPile";
import {organizerApplicationAccess} from "./organizerApplicationAccess";
import type {ApplicationRead} from "./organizerApplicationAccess";

type Response = BalanceOrganizerApplicationsCallableResponse;
type Balance = NonNullable<Response["balance"]>;
type Counted = {id: string; application: OrganizerApplicationDocument};

interface BalanceDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: BalanceDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
};

/** The most people one count reads. */
const maxPeople = 500;
const readsAtOnce = 50;

/** Waiting for an answer, or already let in. */
const countedStatuses = ["submitted", "inReview", "approved"];

/**
 * Everyone waiting or already in on one form, each with their answer to the
 * question the team counts by. The team picks that question themselves, so
 * nothing about a person is counted until they do, and the answers are read
 * when asked for: no stored view holds a copy.
 * @param {CallableRequest<unknown>} request The manager's form, and the
 *   question to count by when they are choosing one.
 * @param {BalanceDeps} deps What the handler reads and writes through.
 * @return {Promise<object>} The people, the question and the event's places.
 */
export async function balanceOrganizerApplicationsHandler(
  request: CallableRequest<unknown>, deps: BalanceDeps = defaultDeps,
): Promise<Response> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    BalanceOrganizerApplicationsCallablePayload
  >(request, validateBalanceOrganizerApplicationsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, actorUid, "balanceOrganizerApplications",
    {maxRequests: 60, windowMs: 60 * 1000});
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid,
    need: "guests"});
  const formRef = db.collection("organizerForms").doc(data.formId);
  const {form, questions} = await db.runTransaction(async (tx) => {
    const form = (await tx.get(formRef)).data() as
      OrganizerFormDocument | undefined;
    if (!form || form.organizerId !== data.organizerId) {
      throw new HttpsError("not-found",
        "We couldn't find that form. It may have been removed.");
    }
    const versionSnap = form.activeVersionId ? await tx.get(
      db.collection("organizerFormVersions").doc(form.activeVersionId)) : null;
    const version = versionSnap?.data() as
      OrganizerFormVersionDocument | undefined;
    const questions = version ? balanceQuestions(version.definition) : [];
    if (data.balance === undefined) return {form, questions};
    if (data.balance) requireAskedBalance(data.balance, questions);
    // Not the form's content, so neither its revision nor its time moves.
    tx.update(formRef, {applicationBalance: data.balance});
    return {form: {...form, applicationBalance: data.balance}, questions};
  });
  const balance = askedBalance(form.applicationBalance ?? null, questions);
  const page = await db.collection("organizerApplications")
    .where("organizerId", "==", data.organizerId)
    .where("formId", "==", data.formId)
    .where("reviewStatus", "in", countedStatuses)
    .limit(maxPeople + 1).get();
  const counted = page.docs.slice(0, maxPeople).map((doc): Counted =>
    ({id: doc.id, application: doc.data() as OrganizerApplicationDocument}));
  const answers = balance ?
    await answersTo(db, counted, balance.questionId) :
    new Map<string, string>();
  return {
    organizerId: data.organizerId,
    formId: data.formId,
    questions,
    balance,
    people: counted.map(({id, application}) => ({
      applicationId: id,
      alreadyIn: application.reviewStatus === "approved",
      ...applicationPileField(application),
      answer: answers.get(id) ?? null,
    })),
    morePeople: page.size > maxPeople,
    event: await eventPlaces(db, form),
  };
}

/** The questions a person has exactly one answer to, contact details aside. */
function balanceQuestions(
  definition: OrganizerFormVersionDocument["definition"]
): Response["questions"] {
  return definition.sections.flatMap((section) => section.questions)
    .filter((question) => question.kind === "singleChoice" &&
      question.privacyClass !== "contact" && question.options.length > 1)
    .slice(0, 100)
    .map(({questionId, label, options}) => ({questionId, label,
      options: options.map(({value, label}) => ({value, label}))}));
}

/** The balance while the live form still asks its question, else null. */
function askedBalance(balance: Balance | null,
  questions: Response["questions"]): Balance | null {
  const question = questions.find((item) =>
    item.questionId === balance?.questionId);
  if (!balance || !question) return null;
  return {questionId: balance.questionId, goals: balance.goals.filter((goal) =>
    question.options.some((option) => option.value === goal.value))};
}

function requireAskedBalance(balance: Balance,
  questions: Response["questions"]): void {
  const values = new Set(balance.goals.map((goal) => goal.value));
  if (values.size !== balance.goals.length ||
      askedBalance(balance, questions)?.goals.length !== balance.goals.length) {
    throw new HttpsError("invalid-argument",
      "Choose a question this form asks with a single answer.");
  }
}

/** Each person's answer, through the same access their detail page has. */
async function answersTo(db: FirebaseFirestore.Firestore, counted: Counted[],
  questionId: string): Promise<Map<string, string>> {
  const versions = new Map<string,
    Promise<FirebaseFirestore.DocumentSnapshot>>();
  const read: ApplicationRead = (collection, id) => {
    const get = () => db.collection(collection).doc(id).get();
    if (collection !== "organizerFormVersions") return get();
    const version = versions.get(id) ?? get();
    versions.set(id, version);
    return version;
  };
  const answers = new Map<string, string>();
  for (let start = 0; start < counted.length; start += readsAtOnce) {
    await Promise.all(counted.slice(start, start + readsAtOnce)
      .map(async ({id, application}) => {
        const access = await organizerApplicationAccess({db, application, read,
          applicationId: id});
        const value = access.answers.find((answer) =>
          answer.questionId === questionId)?.value.optionValues[0];
        if (value) answers.set(id, value);
      }));
  }
  return answers;
}

async function eventPlaces(db: FirebaseFirestore.Firestore,
  form: OrganizerFormDocument): Promise<Response["event"]> {
  if (form.defaultTargetKind !== "event" || !form.defaultTargetId) return null;
  const event = (await db.collection("events").doc(form.defaultTargetId).get())
    .data() as EventDocument | undefined;
  if (event?.organizerId !== form.organizerId ||
      event.capacityLimit === undefined) return null;
  return {eventId: form.defaultTargetId, capacity: event.capacityLimit,
    booked: event.bookedCount ?? 0};
}

export const balanceOrganizerApplications = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 20},
  {
    name: "balanceOrganizerApplications",
    policy: organizerManagers,
    input: validateBalanceOrganizerApplicationsCallablePayload,
    handler: (request) => balanceOrganizerApplicationsHandler(request),
  },
);
