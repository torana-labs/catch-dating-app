import type {ValidateFunction} from "ajv";

import type {UserProfileDocument} from
  "../generated/firestoreAdminTypes";
import {lazyValidator} from "../generated/schemaValidationRuntime";
import {validateUserProfileDocument} from
  "../generated/validators/userProfileDocument";

/**
 * A person's record as it can really be stored: a whole profile, or the short
 * marker that account deletion leaves (domain/profiles/accountErasure.ts).
 * The marker has `deleted: true` and almost nothing else, so check `deleted`
 * before relying on any other field.
 */
export const validateStoredUser = lazyValidator<UserProfileDocument>({
  anyOf: [
    withoutId(validateUserProfileDocument.schema as Record<string, unknown>),
    {
      type: "object",
      required: ["deleted"],
      properties: {deleted: {const: true}},
    },
  ],
}) as ValidateFunction<UserProfileDocument>;

function withoutId(schema: Record<string, unknown>): Record<string, unknown> {
  return Object.fromEntries(Object.entries(schema)
    .filter(([key]) => key !== "$id"));
}
