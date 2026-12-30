import type {OnboardingDraftDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {readRecord} from
  "../../platform/records/checkedReads";
import {validateOnboardingDraftDocument} from
  "../../platform/generated/validators/onboardingDraftDocument";

// The private onboarding draft a verified guest finds in the app. Booking,
// checkout and event-day commands start one inside their own transaction.

const draftRef = (db: FirebaseFirestore.Firestore, uid: string) =>
  db.collection("onboarding_drafts").doc(uid);

/** Builds the private Consumer onboarding seed for an OTP-only attendee. */
export function onboardingDraftSeed(params: {
  displayName: string;
  phoneE164: string;
}): OnboardingDraftDocument {
  const phone = splitSupportedPhone(params.phoneE164);
  return {
    step: 1,
    draftVersion: 2,
    firstName: params.displayName.trim().slice(0, 80),
    lastName: "",
    phoneNumber: phone.nationalNumber,
    countryCode: phone.countryCode,
  };
}

/**
 * Reads whether the guest already has a draft. The returned step stages one
 * from the verified booking details unless they do.
 */
export async function prepareOnboardingDraft(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  uid: string
): Promise<(params: {displayName: string; phoneE164: string}) => void> {
  const ref = draftRef(db, uid);
  const existing = await tx.get(ref);
  return (params) => {
    if (!existing.exists) tx.create(ref, onboardingDraftSeed(params));
  };
}

/**
 * Reads the guest's draft so event-day answers can fill its blanks. The
 * returned step merges the caller's patch.
 */
export async function prepareOnboardingPrefill(
  tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore,
  uid: string
): Promise<{
  existing: OnboardingDraftDocument | null;
  apply: (patch: OnboardingDraftDocument) => void;
}> {
  const ref = draftRef(db, uid);
  const snap = await tx.get(ref);
  return {
    existing: snap.exists ? readRecord(snap,
      validateOnboardingDraftDocument) : null,
    apply: (patch) => {
      tx.set(ref, patch, {merge: true});
    },
  };
}

function splitSupportedPhone(phoneE164: string): {
  countryCode: string;
  nationalNumber: string;
} {
  for (const countryCode of ["+977", "+91", "+61", "+1"]) {
    if (phoneE164.startsWith(countryCode)) {
      return {
        countryCode,
        nationalNumber: phoneE164.slice(countryCode.length),
      };
    }
  }
  return {countryCode: "", nationalNumber: phoneE164};
}
