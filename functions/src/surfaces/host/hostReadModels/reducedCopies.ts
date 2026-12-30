import {isDeepStrictEqual} from "node:util";
import type {
  EventAttendeeDocument,
  HostApplicationDetailViewDocument,
  HostContactDetailViewDocument,
  HostContactSummaryDocument,
  HostEventSetupViewDocument,
  HostResponseSummaryDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {asksForContactDetails, withoutContactDetails} from
  "../../../platform/access/contactDetails";
import {defineProjections} from "../../../platform/dispatch/runtime";
import {readCopy} from
  "../../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";

/**
 * Rules allow or refuse a whole record; they cannot hide one field. So a
 * record that carries a guest's contact details or money has reduced copies
 * of the same shape, for the hosts the owner has not given those to:
 *
 * - `withoutMoney`: what guests paid is gone.
 * - `namesOnly`: phone numbers, emails and money are gone.
 *
 * A copy lives at `hostReducedCopies/{level}/{collection}/{id}`. The last
 * collection keeps its own name, so it shares the full record's indexes. The
 * app reads the full record and, when the rules refuse it, its copy.
 */
export type ReducedLevel = "withoutMoney" | "namesOnly";

type Reducible = {
  eventAttendees: EventAttendeeDocument;
  hostApplicationDetailViews: HostApplicationDetailViewDocument;
  hostContactDetailViews: HostContactDetailViewDocument;
  hostContactSummaries: HostContactSummaryDocument;
  hostEventSetupViews: HostEventSetupViewDocument;
  hostResponseSummaries: HostResponseSummaryDocument;
};
export type ReducedCollection = keyof Reducible;
type Reducers = {
  [C in ReducedCollection]:
    Partial<Record<ReducedLevel, (record: Reducible[C]) => Reducible[C]>>;
};

function attendeeWithoutMoney(attendee: EventAttendeeDocument):
  EventAttendeeDocument {
  const copy: Record<string, unknown> = {...attendee};
  for (const field of ["revenueAmountMinor", "revenueCurrency",
    "revenueSource", "payment", "revenueAllocation", "revenueOrderReference",
    "revenueOrderAmountMinor", "booking"]) delete copy[field];
  return copy as unknown as EventAttendeeDocument;
}

function attendeeNamesOnly(attendee: EventAttendeeDocument):
  EventAttendeeDocument {
  const copy = withoutContactDetails(attendeeWithoutMoney(attendee));
  return copy.displayName === attendee.displayName ? copy :
    {...copy, searchName: copy.displayName.toLowerCase()};
}

function contactNamesOnly(view: HostContactSummaryDocument):
  HostContactSummaryDocument {
  const row = withoutContactDetails(view.row);
  return {...view, row, ...(row.displayName === view.row.displayName ? {} :
    {searchName: (row.displayName ?? "").toLowerCase()})};
}

function responseNamesOnly(view: HostResponseSummaryDocument):
  HostResponseSummaryDocument {
  const {response, application} = view.row;
  const identity = response && withoutContactDetails(response.identity);
  const unnamed = identity &&
    identity.displayName !== response.identity.displayName;
  const applicant = application?.applicantDisplayName;
  const applicantUnnamed = applicant !== undefined &&
    (applicant === response?.identity.phoneE164 ||
      applicant === response?.identity.email || looksLikeContact(applicant));
  return {...view, row: {...view.row,
    response: response && identity ? {...response, identity: {...identity,
      ...(unnamed ? {searchName: identity.displayName?.toLowerCase() ?? null} :
        {})}} : response,
    application: application && applicantUnnamed ?
      {...application, applicantDisplayName: "Guest"} : application}};
}

function applicationNamesOnly(view: HostApplicationDetailViewDocument):
  HostApplicationDetailViewDocument {
  const {detail} = view;
  return {...view, detail: {...detail,
    ...(looksLikeContact(detail.applicantDisplayName) ?
      {applicantDisplayName: "Guest"} : {}),
    answers: detail.answers.filter((answer) => !asksForContactDetails(
      {kind: answer.questionKind, privacyClass: answer.privacyClass})),
    outreach: {phoneE164: null, email: null, instagramUrl: null,
      linkedinUrl: null}}};
}

function eventSetupWithoutMoney(view: HostEventSetupViewDocument):
  HostEventSetupViewDocument {
  if (!view.facts) return view;
  const facts = {...view.facts};
  delete facts.grossMinor;
  return {...view, facts};
}

/** A guest who gave no name is saved under their email or number. */
function looksLikeContact(name: string): boolean {
  return /^\S+@\S+\.\S+$/u.test(name) || /^\+?[\d\s()-]{7,}$/u.test(name);
}

const reducers: Reducers = {
  eventAttendees: {withoutMoney: attendeeWithoutMoney,
    namesOnly: attendeeNamesOnly},
  hostApplicationDetailViews: {namesOnly: applicationNamesOnly},
  hostContactDetailViews: {withoutMoney: (view) => ({...view,
    revenue: {coverage: "unavailable", amounts: []},
    events: view.events.map((event) => ({...event, revenues: []}))})},
  hostContactSummaries: {namesOnly: contactNamesOnly},
  hostEventSetupViews: {withoutMoney: eventSetupWithoutMoney},
  hostResponseSummaries: {namesOnly: responseNamesOnly},
};

/** Where the copies of one collection at one level live. */
export function reducedCollectionPath(level: ReducedLevel,
  collection: ReducedCollection): string {
  return `hostReducedCopies/${level}/${collection}`;
}

/** Every reduced copy of one record, by the path of its collection. */
export function reducedCopiesOf<C extends ReducedCollection>(collection: C,
  record: Reducible[C]): Map<string, Reducible[C]> {
  return new Map(Object.entries(reducers[collection]).map(([level, reduce]) =>
    [reducedCollectionPath(level as ReducedLevel, collection),
      (reduce as (value: Reducible[C]) => Reducible[C])(record)]));
}

/** The writes a store makes; a transaction is one. */
type Writer = {
  set(ref: FirebaseFirestore.DocumentReference,
    data: FirebaseFirestore.DocumentData): unknown;
  delete(ref: FirebaseFirestore.DocumentReference): unknown;
};

/** Writes the copies of [record], or deletes them when it is null. */
export function stageReducedCopies<C extends ReducedCollection>(
  writer: Writer, db: FirebaseFirestore.Firestore, collection: C, id: string,
  record: Reducible[C] | null): void {
  if (record) {
    for (const [path, copy] of reducedCopiesOf(collection, record)) {
      writer.set(db.collection(path).doc(id), copy);
    }
    return;
  }
  for (const level of Object.keys(reducers[collection])) {
    writer.delete(db.collection(reducedCollectionPath(
      level as ReducedLevel, collection)).doc(id));
  }
}

/** Writes one record and its copies, or deletes them all, together. */
export function stageWithReducedCopies<C extends ReducedCollection>(
  writer: Writer, db: FirebaseFirestore.Firestore, collection: C, id: string,
  record: Reducible[C] | null): void {
  const ref = db.collection(collection).doc(id);
  if (record) writer.set(ref, record);
  else writer.delete(ref);
  stageReducedCopies(writer, db, collection, id, record);
}

/** Brings one guest's copies in line with the guest record as it is now. */
export async function reconcileAttendeeCopies(db: FirebaseFirestore.Firestore,
  attendeeId: string): Promise<void> {
  await db.runTransaction(async (tx) => {
    const source = await tx.get(db.collection("eventAttendees").doc(attendeeId));
    // A damaged guest record has no copies, so no host reads a stale one.
    stageReducedCopies(tx, db, "eventAttendees", attendeeId,
      readCopy(source, validateEventAttendeeDocument));
  });
}

/**
 * A guest added, changed or removed: the copies that hosts without contact
 * details or money read at the door. Served by dispatchEventAttendees; it
 * re-reads its source, so a retry or a replay converges.
 */
export const hostReducedCopyAttendeeProjections = defineProjections(
  "eventAttendees", [{
    id: "hostReducedAttendeeCopies", kind: "projection",
    when: (change) => !isDeepStrictEqual(change.before, change.after),
    run: (change, ctx) => reconcileAttendeeCopies(ctx.db, change.documentId),
  }]);
