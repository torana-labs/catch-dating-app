/* firestore-index: transportTrips (
  programId:ASCENDING,
  destinationHotelId:ASCENDING,
  status:ASCENDING,
  departedAt:ASCENDING
) */
import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import type {TransportTripDocument} from
  "../../platform/generated/firestoreAdminTypes";
import type {ProgramHotelHandoverCallableResponse} from
  "../../platform/generated/programHotelHandoverCallableResponse";
import {staffTimestampMillis} from
  "../../platform/access/eventOperatorAuthority";
import {readTripDispatchSnapshot} from
  "./transport/tripManifestProjection";

export type HotelIncomingCar = NonNullable<
  ProgramHotelHandoverCallableResponse["incomingCars"]>[number];

const INCOMING_CAR_LIMIT = 50;
/** A car nobody marked arrived stops showing as on its way after a day. */
const INCOMING_CAR_MILLIS = 24 * 60 * 60 * 1000;

/** The recorded passengers, or none when the record can't be trusted: the
 *  desk still sees the car and its head count. */
function recordedDispatch(tripId: string, trip: TransportTripDocument) {
  try {
    return readTripDispatchSnapshot(trip);
  } catch (error) {
    logger.warn("Hotel link hid a trip's passengers.", {tripId,
      reason: error instanceof Error ? error.message : String(error)});
    return undefined;
  }
}

/**
 * The cars on their way to one hotel, first to leave first, with who is in
 * each and the room they are going to. Rooms come from the caller's list of
 * this hotel's stays, so a passenger staying elsewhere shows no room. No
 * phone numbers, notes, driver or rate leave the server.
 */
export async function readHotelIncomingCars(params: {
  db: FirebaseFirestore.Firestore;
  programId: string;
  organizerId: string;
  hotelId: string;
  nowMillis: number;
  roomByGuest: ReadonlyMap<string, string | null>;
}): Promise<HotelIncomingCar[]> {
  const {db, programId, organizerId, hotelId, nowMillis, roomByGuest} = params;
  const [tripSnap, pickupSnap] = await Promise.all([
    db.collection("transportTrips")
      .where("programId", "==", programId)
      .where("destinationHotelId", "==", hotelId)
      .where("status", "==", "enRoute")
      .where("departedAt", ">=", admin.firestore.Timestamp.fromMillis(
        nowMillis - INCOMING_CAR_MILLIS))
      .orderBy("departedAt").limit(INCOMING_CAR_LIMIT).get(),
    db.collection("programPickupPoints")
      .where("programId", "==", programId).limit(32).get(),
  ]);
  const pickups = new Map<string, string>();
  for (const doc of pickupSnap.docs) {
    const pickup = doc.data();
    if (pickup.organizerId === organizerId &&
        typeof pickup.label === "string") {
      pickups.set(doc.id, pickup.label);
    }
  }
  return tripSnap.docs.flatMap((doc) => {
    const trip = doc.data() as TransportTripDocument;
    if (trip.organizerId !== organizerId || trip.kind !== "guestTransfer") {
      return [];
    }
    const recorded = recordedDispatch(doc.id, trip);
    return [{
      tripId: doc.id,
      plateDisplay: trip.plateDisplay,
      vehicleLabel: recorded?.vehicleClass.label ?? null,
      pickupLabel: pickups.get(trip.pickupPointId) ?? null,
      departedAtMillis: staffTimestampMillis(trip.departedAt),
      passengerCount: trip.passengerCount,
      passengers: (recorded?.manifest ?? []).map((entry) => ({
        displayName: entry.guestDisplayName,
        people: entry.passengers,
        roomLabel: roomByGuest.get(entry.guestId) ?? null,
      })),
    }];
  });
}
