import {eventSetupDefaultsDependencies} from "./dependencies";
import {
  EventSetupDefaultsDependencies, projectManagerEventSetupDefaults,
} from "./service";
import type {OrganizerDocument} from
  "../../../platform/generated/firestoreAdminTypes";

/** For tests: the defaults org1's manager last reviewed, as screens show. */
export async function reviewedDefaults(db: FirebaseFirestore.Firestore,
  deps: EventSetupDefaultsDependencies = eventSetupDefaultsDependencies(db)) {
  return db.runTransaction(async (tx) => {
    const read = async (name: string) =>
      (await tx.get(db.collection(name).doc("org1"))).data();
    return projectManagerEventSetupDefaults("org1",
      await read("organizers") as OrganizerDocument,
      await read("organizerEventSetupDefaults"), deps);
  });
}
