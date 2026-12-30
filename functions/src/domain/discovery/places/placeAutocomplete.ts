import * as admin from "firebase-admin";
import {requireAuth} from "../../../platform/access/auth";
import {normalizePayloadStrings} from "../../../platform/callables/callablePayloadNormalization";
import type {PlaceDetailsCallablePayload} from
  "../../../platform/generated/placeDetailsCallablePayload";
import type {PlacesAutocompleteCallablePayload} from
  "../../../platform/generated/placesAutocompleteCallablePayload";
import {
  validatePlaceDetailsCallablePayload,
} from "../../../platform/generated/validators/placeDetailsInput";
import {
  validatePlacesAutocompleteCallablePayload,
} from "../../../platform/generated/validators/placesAutocompleteInput";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {
  autocompletePlaces,
  getPlaceDetails,
  googleMapsPlacesApiKey,
} from "./googlePlaces";
import {signedIn} from "../../../platform/callables/policies";
import {callableWithSecrets} from "../../../platform/callables/callable";

export const placesAutocomplete = callableWithSecrets(
  [googleMapsPlacesApiKey],
  {},
  {
    name: "placesAutocomplete",
    policy: signedIn,
    input: validatePlacesAutocompleteCallablePayload,
    handler: async (request) => {
      const userId = requireAuth(request);
      const payload = validateCallableWithAjv<
        PlacesAutocompleteCallablePayload
      >(
        request,
        validatePlacesAutocompleteCallablePayload,
        normalizePlacesAutocompletePayload
      );
      await checkRateLimit(admin.firestore(), userId, "placesAutocomplete", {
        maxRequests: 60, windowMs: 60 * 1000,
      });

      return {
        predictions: await autocompletePlaces(payload),
      };
    },
  },
);

export const placeDetails = callableWithSecrets([googleMapsPlacesApiKey], {}, {
  name: "placeDetails",
  policy: signedIn,
  input: validatePlaceDetailsCallablePayload,
  handler: async (request) => {
    const userId = requireAuth(request);
    const payload = validateCallableWithAjv<PlaceDetailsCallablePayload>(
      request,
      validatePlaceDetailsCallablePayload,
      normalizePlaceDetailsPayload
    );
    await checkRateLimit(admin.firestore(), userId, "placeDetails", {
      maxRequests: 30, windowMs: 60 * 1000,
    });

    return {
      place: await getPlaceDetails(payload),
    };
  },
});

/**
 * Trims Places autocomplete payload text before schema validation.
 * @param {unknown} data Raw callable payload.
 * @return {unknown} Normalized payload.
 */
function normalizePlacesAutocompletePayload(data: unknown): unknown {
  return normalizePayloadStrings(data, {
    stringFields: ["input", "sessionToken", "countryIsoCode"],
  });
}

/**
 * Trims Places details payload text before schema validation.
 * @param {unknown} data Raw callable payload.
 * @return {unknown} Normalized payload.
 */
function normalizePlaceDetailsPayload(data: unknown): unknown {
  return normalizePayloadStrings(data, {
    stringFields: ["placeId", "sessionToken"],
  });
}
