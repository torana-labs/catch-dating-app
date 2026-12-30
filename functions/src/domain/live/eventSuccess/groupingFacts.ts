import {isActivityListRule, type EventGroupingRule} from
  "../../formats/eventRunSettings";
import type {AssignmentParticipant} from "./assignmentOptimizer";
import type {AssignmentFeatureMode, GroupingFactValues} from
  "./assignmentFeatureScoring";
import {readListed, readRecordIfAny, readRecords} from
  "../../../platform/records/checkedReads";
import {validateOrganizerContactTagVocabularyDocument} from
  "../../../platform/generated/validators/organizerContactTagVocabularyDocument";
import {validateOrganizerContactDocument} from
  "../../../platform/generated/validators/organizerContactDocument";
import {validateOrganizerContactTraitDocument} from
  "../../../platform/generated/validators/organizerContactTraitDocument";

// What an event's rules can know about a guest besides their form answers.
// Every fact ends up as one value per guest, so the engine scores a contact
// tag, a skill level and a college the same way.

const IN_FILTER = 30;
const CONTACTS_PER_GUEST = 5;

/** Someone checked in tonight has not "been before" because of tonight. */
const CHECK_IN_LEAD_MS = 12 * 60 * 60 * 1000;

const MODES = {
  together: "preferSimilar",
  split: "preferDifferent",
  balance: "balanceAcrossGroups",
  oneOfEach: "coverAcrossGroups",
} as const satisfies Record<EventGroupingRule["mode"], AssignmentFeatureMode>;

/** The three steps the Host rule sheet saves for a form rule. */
const WEIGHTS = {light: 1, medium: 2, strong: 3} as const satisfies
  Record<EventGroupingRule["strength"], number>;

const ATTRIBUTE_LABELS: Readonly<Record<string, string>> = {
  paceBand: "Pace",
  skillBand: "Skill level",
  roleBand: "Role",
  gender: "Gender",
  ageBand: "Age group",
};

/** A rule's mode and weight, as the engine reads them. */
export function engineRuleFor(rule: EventGroupingRule): {
  mode: AssignmentFeatureMode;
  weight: number;
} {
  return {mode: MODES[rule.mode], weight: WEIGHTS[rule.strength]};
}

/** One fact with what to call it in the result an organizer reads. */
export interface LabelledFact extends GroupingFactValues {
  label: string;
  /** Whether the engine scores it here, not through the activity lists. */
  scored: boolean;
}

/** Works out every rule's fact for these guests, form answers aside. */
export async function loadGroupingFacts(params: {
  db: FirebaseFirestore.Firestore;
  organizerId: string;
  rules: EventGroupingRule[];
  guests: AssignmentParticipant[];
  eventStartMillis: number;
  /** Whether the older activity lists will apply their own rules. */
  activityListsApply: boolean;
}): Promise<LabelledFact[]> {
  const {db, organizerId, guests} = params;
  const rules = params.rules.filter(({fact}) => fact.source !== "form");
  const needs = (source: EventGroupingRule["fact"]["source"]) =>
    rules.some(({fact}) => fact.source === source);
  const contacts = needs("contactTag") || needs("attendance") ?
    await loadContacts(db, organizerId, guests.map(({uid}) => uid)) :
    new Map<string, {id: string; tagIds: string[]}>();
  const [returning, tagLabels] = await Promise.all([
    needs("attendance") ?
      loadReturning(db, contacts, params.eventStartMillis) :
      new Set<string>(),
    needs("contactTag") ? loadTagLabels(db, organizerId) :
      new Map<string, string>(),
  ]);
  return rules.map((rule) => {
    const {source, key} = rule.fact;
    const valuesByUid = new Map<string, string>();
    for (const {uid, activityAttributes} of guests) {
      if (source === "contactTag") {
        valuesByUid.set(uid,
          contacts.get(uid)?.tagIds.includes(key) ? "with" : "without");
      } else if (source === "attendance") {
        valuesByUid.set(uid, returning.has(uid) ? "returning" : "new");
      } else {
        const value = activityAttributes?.[key];
        if (value !== null && value !== undefined && value !== "") {
          valuesByUid.set(uid, String(value));
        }
      }
    }
    return {
      ruleId: `${source}.${key}`,
      ...engineRuleFor(rule),
      valuesByUid,
      label: source === "contactTag" ? tagLabels.get(key) ?? "Contact tag" :
        source === "attendance" ? "Been before" :
          ATTRIBUTE_LABELS[key] ?? key,
      scored: !params.activityListsApply || !isActivityListRule(rule),
    };
  });
}

/** The organizer's own contact for each guest who has one. */
async function loadContacts(
  db: FirebaseFirestore.Firestore, organizerId: string, uids: string[]
): Promise<Map<string, {id: string; tagIds: string[]}>> {
  const batches: string[][] = [];
  for (let at = 0; at < uids.length; at += IN_FILTER) {
    batches.push(uids.slice(at, at + IN_FILTER));
  }
  const snaps = await Promise.all(batches.map((batch) =>
    db.collection("organizerContacts")
      .where("organizerId", "==", organizerId)
      .where("linkedUid", "in", batch)
      .limit(IN_FILTER * CONTACTS_PER_GUEST).get()));
  const contacts = new Map<string, {id: string; tagIds: string[]}>();
  for (const {snap: doc, data: contact} of readRecords(snaps.flatMap((snap) => snap.docs),
    validateOrganizerContactDocument)) {
    const uid = contact.linkedUid;
    if (!uid || contacts.has(uid) || contact.deletedAt ||
        contact.mergedIntoContactId) continue;
    contacts.set(uid, {id: doc.id, tagIds: contact.manualTagIds ?? []});
  }
  return contacts;
}

/** Guests who came to one of this organizer's events before this one. */
async function loadReturning(
  db: FirebaseFirestore.Firestore,
  contacts: ReadonlyMap<string, {id: string}>,
  eventStartMillis: number
): Promise<Set<string>> {
  const entries = [...contacts];
  const returning = new Set<string>();
  for (let at = 0; at < entries.length; at += 200) {
    const batch = entries.slice(at, at + 200);
    const snaps = await db.getAll(...batch.map(([, {id}]) =>
      db.collection("organizerContactTraits").doc(id)));
    snaps.forEach((snap, index) => {
      const first = readListed(snap,
        validateOrganizerContactTraitDocument)?.firstAttendedAt;
      if (first && first.toMillis() < eventStartMillis - CHECK_IN_LEAD_MS) {
        returning.add(batch[index][0]);
      }
    });
  }
  return returning;
}

async function loadTagLabels(
  db: FirebaseFirestore.Firestore, organizerId: string
): Promise<Map<string, string>> {
  const snap = await db.collection("organizerContactTagVocabularies")
    .doc(organizerId).get();
  const tags = readRecordIfAny(snap,
    validateOrganizerContactTagVocabularyDocument)?.tags ?? [];
  return new Map(tags.map((tag) => [tag.tagId, tag.label]));
}
