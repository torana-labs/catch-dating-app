// The copy steps tool/data/migrate_firestore_consolidation.mjs still has to
// run; see ./copy_forward.mjs for what a step may do. The 53 finished steps
// were removed on 29 Dec 2026, after a dry run in production found nothing
// left for them. Drop a step here once production needs no more of it.
import {createFunctionsRequire} from "../../lib/repo_paths.mjs";

let guestEventModules = null;
function functionsGuestEvents() {
  try {
    const load = createFunctionsRequire();
    guestEventModules ??= {
      entry: load("./lib/domain/discovery/guestEvents/eventGuestEntry.js"),
      status: load("./lib/domain/discovery/guestEvents/guestEventStatus.js"),
      card: load("./lib/domain/discovery/guestEvents/guestEventCard.js"),
    };
  } catch (error) {
    throw new Error(
      "The guest-event-cards migration needs compiled Functions; " +
      `run \`npm --prefix functions run build\` first (${error.message}).`,
    );
  }
  return guestEventModules;
}

/** One clock per run, so a row reached from two sources is identical. */
const guestEventNowMillis = Date.now();

const validId = (value) => typeof value === "string" && value.length > 0 && !value.includes("/");

/**
 * The guest's records for one event, in the order the migration reads them:
 * their booking, then roster rows, website and offer payments, applications
 * and offer invitations. Only the first creates the row.
 */
async function guestEventSourcePaths(db, eventId, uid) {
  const byId = (snap) => snap.docs.map((doc) => doc.ref.path).sort();
  const [booking, roster, payments, applications, invitations] = await Promise.all([
    db.collection("eventBookings").doc(`${eventId}_${uid}`).get(),
    db.collection("eventAttendees").where("eventId", "==", eventId).where("linkedUid", "==", uid).get(),
    db.collection("guestPayments").where("eventId", "==", eventId).where("recipientUid", "==", uid).get(),
    db.collection("organizerApplications").where("targetId", "==", eventId).where("linkedUid", "==", uid).get(),
    db.collection("organizerEventOfferRecipients").where("eventId", "==", eventId).where("recipientUid", "==", uid).get(),
  ]);
  return [
    ...(booking.exists ? [`eventBookings/${eventId}_${uid}`] : []),
    ...byId(roster),
    ...byId({docs: payments.docs.filter((doc) => ["publicEvent", "offer"].includes(doc.data().purpose))}),
    ...byId({docs: applications.docs.filter((doc) => doc.data().targetKind === "event")}),
    ...byId(invitations),
  ];
}

function guestEventStatusStep(source, eventField, personField, accept = () => true) {
  return {
    source,
    target: "guestEventStatuses",
    skipReason: "no event or guest, or another of the guest's records creates the row",
    targetId: async (id, data, db) => {
      const eventId = data[eventField];
      const uid = data[personField];
      if (!validId(eventId) || !validId(uid) || !accept(data)) return null;
      const [first] = await guestEventSourcePaths(db, eventId, uid);
      return first === `${source}/${id}` ? `${eventId}_${uid}` : null;
    },
    transform: (data, id, db) => {
      const {guestEventStatus} = functionsGuestEvents().status;
      return db.runTransaction((tx) => guestEventStatus({db, tx,
        eventId: data[eventField], uid: data[personField], nowMillis: guestEventNowMillis}));
    },
  };
}

/**
 * guestEventStatusStep for rows that do not exist yet: an existing row is
 * skipped (the fill step adds its new fields) instead of compared, so a run
 * after the triggers wrote rows never reports conflicts.
 */
function missingGuestEventStatusStep(source, eventField, personField) {
  const step = guestEventStatusStep(source, eventField, personField);
  return {
    ...step,
    skipReason: `${step.skipReason}, or the row exists`,
    targetId: async (id, data, db) => {
      const target = await step.targetId(id, data, db);
      if (target === null) return null;
      const row = await db.collection("guestEventStatuses").doc(target).get();
      return row.exists ? null : target;
    },
  };
}

export const MIGRATIONS = [
  {
    name: "guest-event-cards",
    description:
      "Guest booking lists read event cards instead of joining events " +
      "(#1340). Every Catch booking without a guestEventStatuses row " +
      "(waitlisted and cancelled bookings had none) gets one; older rows " +
      "get participationStatus and eventCard; every saved-event edge gets " +
      "eventCard. All from current records, as the guest event triggers now " +
      "write them. Only absent or null fields are added and no document is " +
      "replaced or removed. Build Functions first.",
    steps: [
      missingGuestEventStatusStep("eventBookings", "eventId", "uid"),
      {
        kind: "fill",
        collection: "guestEventStatuses",
        fill: async (data, id, db) => {
          const wanted = ["participationStatus", "eventCard"]
            .filter((field) => data[field] === undefined || data[field] === null);
          if (wanted.length === 0 || !validId(data.eventId) || !validId(data.uid)) {
            return null;
          }
          const {guestEventStatus} = functionsGuestEvents().status;
          const row = await db.runTransaction((tx) => guestEventStatus({db, tx,
            eventId: data.eventId, uid: data.uid, nowMillis: guestEventNowMillis}));
          const fields = Object.fromEntries(wanted
            .filter((field) => row && row[field] !== null && row[field] !== undefined)
            .map((field) => [field, row[field]]));
          return Object.keys(fields).length > 0 ? fields : null;
        },
      },
      {
        kind: "fill",
        collection: "savedEvents",
        fill: async (data, id, db) => {
          if ((data.eventCard !== undefined && data.eventCard !== null) ||
              !validId(data.eventId)) {
            return null;
          }
          const event = await db.collection("events").doc(data.eventId).get();
          if (!event.exists) return null;
          const card = functionsGuestEvents().card.guestEventCard(data.eventId,
            event.data());
          return card ? {eventCard: card} : null;
        },
      },
    ],
  },
];

export function migrationsByName(names) {
  if (names.length === 1 && names[0] === "all") return MIGRATIONS;
  return names.map((name) => {
    const migration = MIGRATIONS.find((entry) => entry.name === name);
    if (!migration) {
      throw new Error(
        `Unknown migration "${name}". Known: ${MIGRATIONS.map((m) => m.name).join(", ")}, all.`
      );
    }
    return migration;
  });
}
