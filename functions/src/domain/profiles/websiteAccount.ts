import * as admin from "firebase-admin";
import {Timestamp} from "firebase-admin/firestore";
import {
  HttpsError,
  type CallableRequest,
} from "firebase-functions/v2/https";
import {eventAgeEligibility} from "./eventProfileRequirements";
import {requireAuth} from "../../platform/access/auth";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {isAccountReadyUserProfile} from "../../platform/profiles/profileReadiness";
import {organizerRelationshipId} from "../../platform/access/relationshipDocuments";
import {newAccountProfile} from "./newAccount";
import {readAccountSections} from "./websiteAccountSections";
import {validateManageWebsiteAccountCallablePayload} from
  "../../platform/generated/validators/manageWebsiteAccountInput";
import {validateUserProfileDocument} from
  "../../platform/generated/validators/userProfileDocument";
import {validateStoredUser} from "../../platform/records/storedUser";
import {userProfileDocumentSchema} from
  "../../platform/generated/schemas/userProfileDocument";
import type {ManageWebsiteAccountCallableResponse as Account} from
  "../../platform/generated/manageWebsiteAccountCallableResponse";
import type {
  EventDocument,
} from "../../platform/generated/firestoreAdminTypes";
import {readRecord, readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../platform/generated/validators/eventDocument";

export interface AccountDeps {
  db: () => FirebaseFirestore.Firestore;
  now: () => Date;
  loadUser: (uid: string) => Promise<{
    uid: string;
    disabled: boolean;
    phoneNumber?: string;
  }>;
  rateLimit: typeof checkRateLimit;
  /** Events: the published event, or a rejection. */
  requirePublicEvent: (event: EventDocument) => EventDocument;
}
export const websiteAccountPlatformDeps:
Omit<AccountDeps, "requirePublicEvent"> = {
  db: () => admin.firestore(),
  now: () => new Date(),
  loadUser: (uid) => admin.auth().getUser(uid),
  rateLimit: checkRateLimit,
};

/** Same Firebase UID and users document as the apps; no social opt-in. */
export async function manageWebsiteAccountHandler(
  request: CallableRequest<unknown>,
  deps: AccountDeps
): Promise<Account> {
  const uid = requireAuth(request);
  const data = validateCallableWithAjv(
    request,
    validateManageWebsiteAccountCallablePayload
  );
  const db = deps.db();
  await deps.rateLimit(db, uid, "manageWebsiteAccount", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  const account = await db.runTransaction(async (tx) => {
    const ref = db.collection("users").doc(uid);
    const [snapshot, deleted, authUser, follow, eventSnapshot] =
      await Promise.all([
        tx.get(ref),
        tx.get(db.collection("deletedUsers").doc(uid)),
        deps.loadUser(uid),
        data.organizerId ?
          tx.get(
            db
              .collection("organizerFollows")
              .doc(organizerRelationshipId(data.organizerId, uid))
          ) :
          null,
        data.eventId ?
          tx.get(db.collection("events").doc(data.eventId)) :
          null,
      ]);
    const current = readRecordIfAny(snapshot, validateStoredUser);
    if (
      authUser.uid !== uid ||
      authUser.disabled ||
      deleted.exists ||
      current?.deleted === true ||
      current?.deletedAt != null
    ) {
      throw new HttpsError("permission-denied", "Account is unavailable.");
    }
    if (eventSnapshot && !eventSnapshot.exists) {
      throw new HttpsError("not-found", "Event not found.");
    }
    const event = eventSnapshot ?
      deps.requirePublicEvent(readRecord(eventSnapshot,
        validateEventDocument)) :
      null;
    const phone = authUser.phoneNumber ?? null;
    let profile = current;
    if (data.action === "complete") {
      if (data.expectedUid !== uid) {
        throw new HttpsError("aborted", "Your signed-in account changed.");
      }
      if (
        !phone ||
        !/^\+[1-9][0-9]{7,14}$/u.test(phone) ||
        request.auth?.token.phone_number !== phone
      ) {
        throw new HttpsError(
          "failed-precondition",
          "Verify your current phone before continuing."
        );
      }
      if ((current?.profileRevision ?? 0) !== data.expectedProfileRevision) {
        throw new HttpsError(
          "aborted",
          "Your account changed. Review the latest details and try again."
        );
      }
      const displayName = data.displayName.trim();
      const birthday =
        data.dateOfBirth === undefined ?
          undefined :
          accountBirthDate(data.dateOfBirth, deps.now());
      profile = {
        ...newAccountProfile(displayName, phone),
        ...current,
        name: current?.name?.trim() || displayName,
        displayName,
        phoneNumber: phone,
        ...(birthday ? {dateOfBirth: Timestamp.fromDate(birthday)} : {}),
        profileRevision: (current?.profileRevision ?? 0) + 1,
      };
      const legacy = new Set(
        userProfileDocumentSchema["x-legacy-tolerated-fields"] as string[]
      );
      const validationData = Object.fromEntries(
        Object.entries(profile).filter(([key]) => !legacy.has(key))
      );
      if (!validateUserProfileDocument(validationData)) {
        throw new HttpsError(
          "invalid-argument",
          "Review your account details before continuing."
        );
      }
      tx.set(ref, profile);
    }
    return {
      uid,
      accountReady: Boolean(
        profile &&
        isAccountReadyUserProfile(profile) &&
        profile.phoneNumber === phone
      ),
      displayName:
        profile?.displayName?.trim() || profile?.name?.trim() ||
        profile?.firstName?.trim() || "",
      phoneNumber: phone,
      dateOfBirth:
        profile?.dateOfBirth?.toDate().toISOString().slice(0, 10) ?? null,
      profileRevision: profile?.profileRevision ?? 0,
      following: follow ? follow.data()?.status === "active" : null,
      eventAge: event ? eventAgeEligibility(event, profile, deps.now()) : null,
    } satisfies Account;
  });
  // The account page's own-record sections are read only after the guards
  // above confirm the account is live, and never inside the transaction.
  if (data.action !== "read" || !data.sections) return account;
  return {
    ...account,
    ...await readAccountSections(db, uid, data.sections),
  };
}

/** Optional birth dates are real dates, not an adult-only account gate. */
export function accountBirthDate(value: string, today: Date): Date {
  const birthday = new Date(`${value}T00:00:00.000Z`);
  const current = new Date(today.toISOString().slice(0, 10));
  const oldest = new Date(current);
  oldest.setUTCFullYear(oldest.getUTCFullYear() - 121);
  if (
    !Number.isFinite(birthday.getTime()) ||
    birthday.toISOString().slice(0, 10) !== value ||
    birthday > current ||
    birthday <= oldest
  ) {
    throw new HttpsError("invalid-argument", "Enter a valid date of birth.");
  }
  return birthday;
}
