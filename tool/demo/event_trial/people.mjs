// The made-up people of one trial, how they are marked, and how everything a
// trial made is found and removed again.
import {TrialError, each} from "./world.mjs";

const FIRST = ["Asha", "Birch", "Clover", "Dune", "Ember", "Fern", "Grove", "Hazel", "Indigo", "Juniper", "Kestrel", "Lark", "Maple", "Nova", "Olive",
  "Pine", "Quill", "Reed", "Sage", "Tansy"];
const LAST = ["Sample", "Example", "Placeholder", "Trial"];

/** Numbers 555-0100 to 555-0199 are kept for fiction, so no one can own one. */
export const phoneFor = (areaCode, index) => `+1${areaCode}55501${String(index).padStart(2, "0")}`;

export const markOf = (runId) => ({synthetic: true, seedPrefix: runId});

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
  const eventIds = events.map(({id}) => id);
  const found = new Map([...users, ...organizers, ...events].map((doc) => [doc.ref.path, doc.ref]));
  const skipped = [];
  const searches = (await db.listCollections()).flatMap((collection) => [["organizerId", organizerIds], ["eventId", eventIds],
    ...["uid", "userId", "linkedUid", "actorUid", "respondentUid", "phoneE164"].map((field) =>
      [field, field === "phoneE164" ? users.map((doc) => doc.data().phoneNumber) : uids])].flatMap(([field, values]) =>
    Array.from({length: Math.ceil(values.length / 30)}, (_, page) => ({collection, field, values: values.slice(page * 30, page * 30 + 30)}))));
  await each(searches, async ({collection, field, values}) => {
    try {
      for (const doc of (await collection.where(field, "in", values).get()).docs) found.set(doc.ref.path, doc.ref);
    } catch (error) {
      skipped.push(`${collection.id}.${field}: ${error.message.split("\n")[0]}`);
    }
  }, 24);
  return {uids, organizerIds, eventIds, refs: [...found.values()], skipped};
}

/** Removes it all; the marked accounts and organizer go last, so a stopped run can be repeated. */
export async function removeTrial({db, auth, bucket}, runId, trial) {
  const last = new Set([...trial.uids.map((id) => `users/${id}`), ...trial.organizerIds.map((id) => `organizers/${id}`), ...trial.eventIds.map((id) => `events/${id}`)]);
  await each(trial.eventIds, (id) => bucket.deleteFiles({prefix: `events/${id}/`}));
  const drop = (refs) => each(refs, (ref) => db.recursiveDelete(ref), 16);
  await drop(trial.refs.filter(({path}) => !last.has(path)));
  await drop(trial.refs.filter(({path}) => path.startsWith("events/") && last.has(path)));
  if (trial.uids.length) await auth.deleteUsers(trial.uids);
  await drop(trial.refs.filter(({path}) => !path.startsWith("events/") && last.has(path)));
}
