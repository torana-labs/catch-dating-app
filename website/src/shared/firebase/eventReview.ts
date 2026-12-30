import type {ConfigureEventRegistrationCallablePayload} from "../../../../functions/src/platform/generated/configureEventRegistrationCallablePayload";
import type {ConfigureEventRegistrationCallableResponse} from "../../../../functions/src/platform/generated/configureEventRegistrationCallableResponse";
import type {EventPublicationCallableResponse} from "../../../../functions/src/platform/generated/eventPublicationCallableResponse";
import type {PlaceDetailsCallablePayload} from "../../../../functions/src/platform/generated/placeDetailsCallablePayload";
import type {PlacesAutocompleteCallablePayload} from "../../../../functions/src/platform/generated/placesAutocompleteCallablePayload";
import type {PrivateEventSetupMutationCallableResponse} from "../../../../functions/src/platform/generated/privateEventSetupMutationCallableResponse";
import type {SetEventPublicationCallablePayload} from "../../../../functions/src/platform/generated/setEventPublicationCallablePayload";
import type {UpdateOrganizerCallablePayload} from "../../../../functions/src/platform/generated/updateOrganizerCallablePayload";
import type {UpdatePrivateEventDetailsCallablePayload} from "../../../../functions/src/platform/generated/updatePrivateEventDetailsCallablePayload";
import {claimFirebaseConfigured} from "./firebaseConfig";
import {invokeWebsiteCallable} from "./runtime";

/**
 * The event review page's calls: the same callables the Host app uses to
 * search for a place, save it, make an organizer's page public, publish an
 * event and open its website booking. Each checks the signed-in manager.
 */
const capability = "Event review";

/** contracts/callable_responses/places_autocomplete_response.schema.json */
export interface PlacePrediction {
  placeId: string;
  description: string;
  mainText: string;
  secondaryText: string;
}

/** contracts/callable_responses/place_details_response.schema.json */
export interface PlaceDetails {
  placeId: string;
  displayName: string;
  formattedAddress: string;
  latitude: number;
  longitude: number;
}

export async function searchPlaces(payload: PlacesAutocompleteCallablePayload): Promise<PlacePrediction[]> {
  const {predictions} = await invokeWebsiteCallable<PlacesAutocompleteCallablePayload, {predictions: PlacePrediction[]}>(
    "placesAutocomplete", payload, claimFirebaseConfigured, capability);
  return predictions;
}

export async function readPlace(payload: PlaceDetailsCallablePayload): Promise<PlaceDetails> {
  const {place} = await invokeWebsiteCallable<PlaceDetailsCallablePayload, {place: PlaceDetails}>(
    "placeDetails", payload, claimFirebaseConfigured, capability);
  return place;
}

export function saveEventDetails(payload: UpdatePrivateEventDetailsCallablePayload): Promise<PrivateEventSetupMutationCallableResponse> {
  return invokeWebsiteCallable("updatePrivateEventDetails", payload, claimFirebaseConfigured, capability);
}

export function publishEvent(payload: SetEventPublicationCallablePayload): Promise<EventPublicationCallableResponse> {
  return invokeWebsiteCallable("setEventPublication", payload, claimFirebaseConfigured, capability);
}

export function openEventBooking(payload: ConfigureEventRegistrationCallablePayload): Promise<ConfigureEventRegistrationCallableResponse> {
  return invokeWebsiteCallable("configureEventRegistration", payload, claimFirebaseConfigured, capability);
}

export function saveOrganizerPage(payload: UpdateOrganizerCallablePayload): Promise<unknown> {
  return invokeWebsiteCallable("updateOrganizer", payload, claimFirebaseConfigured, capability);
}
