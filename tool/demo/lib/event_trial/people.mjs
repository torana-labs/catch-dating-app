// The made-up people of one trial, how they are marked, and how everything a
// trial made is found and removed again.
import {TrialError, each, sleep} from "./world.mjs";

const FIRST = ["Asha", "Birch", "Clover", "Dune", "Ember", "Fern", "Grove", "Hazel", "Indigo", "Juniper", "Kestrel", "Lark", "Maple", "Nova", "Olive",
  "Pine", "Quill", "Reed", "Sage", "Tansy"];
const LAST = ["Sample", "Example", "Placeholder", "Trial"];

/** Numbers 555-0100 to 555-0199 are kept for fiction, so no one can own one. */
export const phoneFor = (areaCode, index) => `+1${areaCode}55501${String(index).padStart(2, "0")}`;

export const markOf = (runId) => ({synthetic: true, seedPrefix: runId});

/** What the trial's assistant calls itself, so it can be found again. */
export const assistantName = (runId) => `Trial Assistant ${runId}`;

/** One host, two judges and [guests] guests. */
export function castOf(runId, areaCode, guests) {
  if (guests > 90) throw new TrialError("A trial has at most 90 guests.");
  const person = (role, index) => ({uid: `${runId}-${role}`, name: `${FIRST[index % FIRST.length]} ${LAST[Math.floor(index / FIRST.length) % LAST.length]}`,
    phone: phoneFor(areaCode, index)});
  return {host: person("host", 0), judges: [person("judge1", 1), person("judge2", 2)],
    guests: Array.from({length: guests}, (_, index) => person(`guest${String(index + 1).padStart(2, "0")}`, index + 3))};
}

const profileOf = ({name, phone}, runId, admin) => {
  const [firstName, lastName] = name.split(" ");
  return {name, firstName, lastName, displayName: firstName, dateOfBirth: admin.firestore.Timestamp.fromDate(new Date("1996-04-12T00:00:00Z")),
    gender: "man", phoneNumber: phone, profileComplete: true, email: "", instagramHandle: null, profilePrompts: [], profilePhotos: [],
    city: "in-mh-mumbai", latitude: 19.07, longitude: 72.87, interestedInGenders: ["woman"], minAgePreference: 24, maxAgePreference: 34,
    languages: ["english"], activityPreferences: {}, ...Object.fromEntries(["NewCatches", "Messages", "EventReminders", "RunStatusUpdates",
      "OrganizerUpdates", "WeeklyDigest", "ShowOnMap"].map((name) => [`prefs${name}`, false])), ...markOf(runId)};
};

/** Makes their accounts, with every kind of message to them switched off. */
export async function createPeople({admin, db, auth}, runId, people) {
  await each(people, async (person) => {
    await auth.createUser({uid: person.uid, phoneNumber: person.phone, displayName: person.name});
    await db.doc(`users/${person.uid}`).create(profileOf(person, runId, admin));
  });
}

/** What one trial made, found by its mark and never by a guess. */
export async function findTrial({db}, runId) {
  const marked = async (name) => (await db.collection(name).where("seedPrefix", "==", runId).get()).docs;
  const [users, organizers] = await Promise.all([marked("users"), marked("organizers")]);
  for (const doc of [...users, ...organizers]) {
    if (doc.data().synthetic !== true) throw new TrialError(`${doc.ref.path} isn't marked as made up, so nothing was removed.`);
  }
  if (users.some(({id}) => !id.startsWith(`${runId}-`))) throw new TrialError("An account that isn't from this trial carries its mark, so nothing was removed.");
  const uids = users.map(({id}) => id);
  const organizerIds = organizers.map(({id}) => id);
  const events = (await each(organizerIds, async (id) => (await db.collection("events").where("organizerId", "==", id).get()).docs)).flat();
  const trial = {runId, uids, organizerIds, eventIds: events.map(({id}) => id)};
  const {refs, skipped} = await recordsOf({db}, trial);
  return {...trial, refs: [...new Map([...users, ...organizers, ...events].map(({ref}) => ref).concat(refs).map((ref) => [ref.path, ref])).values()], skipped};
}

/**
 * Every record that names one of the trial's own ids. A phone number is never
 * enough: other test data may use the same made-up one.
 */
async function recordsOf({db}, {runId, uids, organizerIds, eventIds}) {
  const found = new Map();
  const skipped = [];
  const search = async (collections, fields) => {
    const searches = collections.flatMap((collection) => fields.flatMap(([field, values]) =>
      Array.from({length: Math.ceil(values.length / 30)}, (_, page) => ({collection, field, values: values.slice(page * 30, page * 30 + 30)}))));
    await each(searches, async ({collection, field, values}) => {
      try {
        for (const doc of (await collection.where(field, "in", values).get()).docs) found.set(doc.ref.path, doc.ref);
      } catch (error) {
        skipped.push(`${collection.id}.${field}: ${error.message.split("\n")[0]}`);
      }
    }, 24);
  };
  const collections = await db.listCollections();
  await search(collections, [["organizerId", organizerIds], ["eventId", eventIds], ["ownerId", [...organizerIds, ...eventIds]],
    ...["uid", "userId", "linkedUid", "actorUid", "respondentUid"].map((field) => [field, uids])]);
  // Background work and the assistant keep the id one level down, or a name.
  const only = (name) => collections.filter(({id}) => id === name);
  await search(only("deliveryMessages"), [["intent.context.organizerId", organizerIds]]);
  await search(only("operationRuns"), [["scope.eventId", eventIds], ["scope.organizerId", organizerIds]]);
  await search(only("agentOAuthClients"), [["clientName", [assistantName(runId)]]]);
  const idsIn = (name) => [...found.values()].filter(({parent}) => parent.id === name).map(({id}) => id);
  const runs = idsIn("operationRuns");
  await search([...only("operationWorkItems"), ...only("operationActionReceipts")], [["runId", runs]]);
  await search(only("operationLeases"), [["resourceId", [...runs, ...idsIn("operationWorkItems")]]]);
  if (only("hostProfiles").length && uids.length) {
    for (const doc of await db.getAll(...uids.map((uid) => db.doc(`hostProfiles/${uid}`)))) if (doc.exists) found.set(doc.ref.path, doc.ref);
  }
  return {refs: [...found.values()], skipped};
}

/**
 * Removes it all. Background work answers a removal by writing a few records
 * again, so it looks until two looks in a row find none. The marked accounts
 * and organizer go last, so a run that stops halfway can be repeated.
 */
export async function removeTrial({db, auth, bucket}, trial, pause = 5000) {
  const last = new Set([...trial.uids.map((id) => `users/${id}`), ...trial.organizerIds.map((id) => `organizers/${id}`)]);
  const drop = (refs) => each(refs, (ref) => db.recursiveDelete(ref), 16);
  const untilQuiet = async (keep) => {
    for (let look = 0, empty = 0; look < 40 && empty < 2; look++) {
      if (look) await sleep(pause);
      const refs = (await recordsOf({db}, trial)).refs.filter(({path}) => !keep.has(path));
      empty = refs.length ? 0 : empty + 1;
      await drop(refs);
    }
  };
  await each(trial.eventIds, (id) => bucket.deleteFiles({prefix: `events/${id}/`}));
  await drop(trial.refs.filter(({path}) => !last.has(path)));
  await untilQuiet(last);
  if (trial.uids.length) await auth.deleteUsers(trial.uids);
  await drop(trial.refs.filter(({path}) => last.has(path)));
  await untilQuiet(new Set());
  return (await recordsOf({db}, trial)).refs.length;
}
