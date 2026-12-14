import type {UserProfileDocument} from "./generated/firestoreAdminTypes";

/**
 * Returns whether two complete profiles satisfy each other's gender and age
 * preferences. Pre-event Cross Paths uses it; callers still own their
 * lifecycle rules. The after-event list stopped filtering on preferences with
 * the Filters screen (#1129), and current app builds no longer store the age
 * range, so an absent range means 18 to 99.
 */
export function isReciprocallyEligible(params: {
  viewer: UserProfileDocument;
  candidate: UserProfileDocument;
  nowMillis: number;
}): boolean {
  const {viewer, candidate, nowMillis} = params;
  if (
    !viewer.gender || !candidate.gender ||
    !viewer.interestedInGenders.includes(candidate.gender) ||
    !candidate.interestedInGenders.includes(viewer.gender)
  ) {
    return false;
  }
  const viewerAge = ageAt(viewer.dateOfBirth, nowMillis);
  const candidateAge = ageAt(candidate.dateOfBirth, nowMillis);
  const viewerRange = normalizedAgeRange(viewer);
  const candidateRange = normalizedAgeRange(candidate);
  return candidateAge !== null && viewerAge !== null &&
    candidateAge >= viewerRange.min &&
    candidateAge <= viewerRange.max &&
    viewerAge >= candidateRange.min &&
    viewerAge <= candidateRange.max;
}

export function ageAt(
  dateOfBirth: FirebaseFirestore.Timestamp | undefined,
  nowMillis: number
): number | null {
  if (!dateOfBirth) return null;
  const birth = new Date(dateOfBirth.toMillis());
  const now = new Date(nowMillis);
  let age = now.getUTCFullYear() - birth.getUTCFullYear();
  const birthdayPending = now.getUTCMonth() < birth.getUTCMonth() ||
    (
      now.getUTCMonth() === birth.getUTCMonth() &&
      now.getUTCDate() < birth.getUTCDate()
    );
  if (birthdayPending) age -= 1;
  return age;
}

function normalizedAgeRange(profile: UserProfileDocument): {
  min: number;
  max: number;
} {
  const minPreference = profile.minAgePreference ?? 18;
  const maxPreference = profile.maxAgePreference ?? 99;
  const lower = Math.min(minPreference, maxPreference);
  const upper = Math.max(minPreference, maxPreference);
  const min = Math.max(18, Math.min(99, lower));
  const max = Math.max(min, Math.min(99, upper));
  return {min, max};
}
