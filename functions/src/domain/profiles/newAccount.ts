import type {UserProfileDocument as Profile} from
  "../../platform/generated/firestoreAdminTypes";

/** Storage defaults do not create questions or grant social visibility. */
export function newAccountProfile(name: string, phone: string): Profile {
  return {
    name,
    displayName: name,
    firstName: "",
    lastName: "",
    phoneNumber: phone,
    email: "",
    profileComplete: false,
    profilePhotos: [],
    profilePrompts: [],
    interestedInGenders: [],
    minAgePreference: 18,
    maxAgePreference: 99,
    languages: [],
    activityPreferences: {
      running: {
        paceMinSecsPerKm: 300,
        paceMaxSecsPerKm: 420,
        preferredDistances: [],
        runningReasons: [],
        preferredRunTimes: [],
        version: 0,
      },
    },
    prefsNewCatches: false,
    prefsMessages: true,
    prefsEventReminders: true,
    prefsRunStatusUpdates: false,
    prefsOrganizerUpdates: false,
    prefsWeeklyDigest: false,
    prefsShowOnMap: false,
    prefsShowInCrossPaths: false,
    prefsCrossPathsInvitations: false,
  };
}

/**
 * The account someone needs to run an organizer page, made from their name
 * and verified phone when they have none. The website makes it at sign-in
 * (manageWebsiteAccount); someone who only uses Catch Host gets it here, with
 * their first claim. Read the account before the transaction's writes.
 * @return {Function} Stages the account, or nothing when one exists or the
 *   caller has no verified phone.
 */
export async function prepareMissingAccount(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  person: {uid: string; name: string; verifiedPhone: string | undefined}
): Promise<() => void> {
  const ref = db.collection("users").doc(person.uid);
  const {verifiedPhone} = person;
  if ((await tx.get(ref)).exists || !verifiedPhone) return () => undefined;
  return () => {
    tx.set(ref, newAccountProfile(person.name, verifiedPhone));
  };
}
