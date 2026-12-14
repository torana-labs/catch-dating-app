import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import type {UserProfileDocument} from "./generated/firestoreAdminTypes";
import {isReciprocallyEligible} from "./relationshipEligibility";

const nowMillis = Date.parse("2026-12-14T00:00:00.000Z");

// Current app builds stopped storing an age range with the Filters screen
// (#1129); profiles from released builds still carry one.
test("a profile without a stored age range accepts every adult age", () => {
  assert.equal(isReciprocallyEligible({
    viewer: profile("man", ["woman"], "1996-01-01"),
    candidate: profile("woman", ["man"], "1960-01-01"),
    nowMillis,
  }), true);
});

test("a stored age range from a released build still applies", () => {
  assert.equal(isReciprocallyEligible({
    viewer: {
      ...profile("man", ["woman"], "1996-01-01"),
      minAgePreference: 24,
      maxAgePreference: 35,
    },
    candidate: profile("woman", ["man"], "1960-01-01"),
    nowMillis,
  }), false);
});

test("gender interest must still be mutual", () => {
  assert.equal(isReciprocallyEligible({
    viewer: profile("man", ["woman"], "1996-01-01"),
    candidate: profile("woman", ["woman"], "1997-01-01"),
    nowMillis,
  }), false);
});

function profile(
  gender: UserProfileDocument["gender"],
  interestedInGenders: UserProfileDocument["interestedInGenders"],
  dateOfBirth: string
): UserProfileDocument {
  return {
    gender,
    interestedInGenders,
    dateOfBirth: admin.firestore.Timestamp.fromDate(new Date(dateOfBirth)),
  } as unknown as UserProfileDocument;
}
