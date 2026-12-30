import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";
import {ValidateFunction} from "ajv";

/**
 * Validates a callable request body against a generated Ajv validator.
 *
 * The optional normalizer keeps input cleanup explicit at the callable
 * boundary; JSON Schema validation itself must stay side-effect free.
 * @param {CallableRequest<unknown>} request The incoming callable request.
 * @param {ValidateFunction<T>} validator Generated Ajv validator.
 * @param {function(unknown): unknown} [normalize] Optional input normalizer.
 * @return {T} Validated request data.
 */
export function validateCallableWithAjv<T>(
  request: CallableRequest<unknown>,
  validator: ValidateFunction<T>,
  normalize: (data: unknown) => unknown = (data) => data
): T {
  const data = normalize(request.data);
  if (validator(data)) return data;
  const message = (validator.errors ?? [])
    .map((error) => {
      const path = error.instancePath
        .split("/")
        .filter((part) => part.length > 0)
        .join(".");
      const additionalProperty =
        error.keyword === "additionalProperties" ?
          (error.params as {additionalProperty?: unknown}).additionalProperty :
          undefined;
      const location = typeof additionalProperty === "string" ?
        [path, additionalProperty].filter(Boolean).join(".") :
        path;
      return location ?
        `${location}: ${error.message ?? "failed validation"}` :
        error.message ?? "failed validation";
    })
    .join("; ");
  throw new HttpsError("invalid-argument", message);
}

/** What both readers need of a snapshot. */
interface Readable {
  ref?: {path: string};
  data(): FirebaseFirestore.DocumentData | undefined;
}

/**
 * Reads a record the caller cannot go on without.
 *
 * A record that is gone answers `not-found` in words a person can read: ids
 * come from links, old screens and other people's deletions, so a missing one
 * is an answer and not a fault. The label goes to the log only.
 *
 * @param {Readable} snap A Firestore snapshot, or what a trigger was handed.
 * @param {string} label The record's kind, for the log.
 * @return {T} The document data cast to T.
 */
export function requireDoc<T>(
  snap: Readable,
  label: string,
): T {
  const data = snap.data();
  if (data === undefined) {
    logger.warn("Record missing", {label, path: snap.ref?.path});
    throw new HttpsError("not-found",
      "We couldn't find that. It may have been removed.");
  }
  return data as T;
}

/**
 * Reads a record that may be missing. The type says so, and the compiler makes
 * the caller answer for it.
 *
 * @param {Readable|null|undefined} snap A Firestore snapshot, if there is one.
 * @return {T|undefined} The document data cast to T, or undefined.
 */
export function docIfAny<T>(snap: Readable | null | undefined): T | undefined {
  return snap?.data() as T | undefined;
}
