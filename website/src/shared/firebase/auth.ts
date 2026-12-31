import {claimFirebaseConfigured, publicEventRegistrationFirebaseConfigured, publicFormsFirebaseConfigured} from "./firebaseConfig";
import type {User} from "firebase/auth";
import {recaptchaSlot} from "@catch/web-data/recaptcha";
import {getFirebaseRuntime} from "./runtime";

/**
 * Website sign-in: auth state watchers, the phone and Google steps, and sign-out.
 */

export interface PublicEventPhoneVerification {
  clear: () => void;
  confirm: (code: string) => Promise<User>;
}

export function watchClaimAuthState(
  callback: (user: User | null) => void
): () => void {
  if (!claimFirebaseConfigured) {
    callback(null);
    return () => undefined;
  }
  let cancelled = false;
  let unsubscribe: () => void = () => undefined;
  void getFirebaseRuntime()
    .then(async (runtime) => {
      if (!runtime) {
        callback(null);
        return;
      }
      const {onAuthStateChanged} = await import("firebase/auth");
      if (cancelled) return;
      unsubscribe = onAuthStateChanged(runtime.auth, callback);
    })
    .catch(() => {
      callback(null);
    });
  return () => {
    cancelled = true;
    unsubscribe();
  };
}

/** Sales contact verification can refresh credentials without changing UID. */
export function watchSalesDemoAuthState(callback: (user: User | null) => void): () => void {
  if (!claimFirebaseConfigured) {callback(null); return () => undefined;}
  let cancelled = false;
  let unsubscribe: () => void = () => undefined;
  void getFirebaseRuntime().then(async (runtime) => {
    if (cancelled) return;
    if (!runtime) {callback(null); return;}
    const {onIdTokenChanged} = await import("firebase/auth");
    if (cancelled) return;
    unsubscribe = onIdTokenChanged(runtime.auth, callback);
  }).catch(() => {if (!cancelled) callback(null);});
  return () => {cancelled = true; unsubscribe();};
}

export const watchEventRuntimeAuthState: typeof watchClaimAuthState = (callback) => watchClaimAuthState(callback);
export const watchPublicFormAuthState: typeof watchClaimAuthState = (callback) => watchClaimAuthState(callback);

export async function signInForClaim() {
  const runtime = await getFirebaseRuntime();
  if (!runtime) {
    throw new Error("Claim sign-in is not configured for this build.");
  }
  const {signInOrLinkClaimGoogle} = await import("./firebaseClaimAccountLinking");
  await signInOrLinkClaimGoogle(runtime.auth);
}

export async function signOutClaimUser() {
  const runtime = await getFirebaseRuntime();
  if (!runtime) return;
  const {signOut} = await import("firebase/auth");
  await signOut(runtime.auth);
}

type FirebaseRuntime = NonNullable<Awaited<ReturnType<typeof getFirebaseRuntime>>>;

/**
 * Sends one code, with a reCAPTCHA element of its own: a page may ask for
 * another code while the last one still works. `clear` is safe to call twice.
 */
async function beginPhoneVerification(
  runtime: FirebaseRuntime, phoneNumber: string, recaptchaContainerId: string
): Promise<PublicEventPhoneVerification> {
  const {RecaptchaVerifier} = await import("firebase/auth");
  const {beginClaimPhoneLink} = await import("./firebaseClaimAccountLinking");
  const slot = recaptchaSlot(recaptchaContainerId);
  const verifier = new RecaptchaVerifier(runtime.auth, slot.element, {size: "invisible"});
  let cleared = false;
  const clear = () => {
    if (cleared) return;
    cleared = true;
    verifier.clear();
    slot.remove();
  };
  try {
    const challenge = await beginClaimPhoneLink(runtime.auth, phoneNumber, verifier);
    return {clear, confirm: async (code) => (await challenge.confirm(code)).user};
  } catch (error) {clear(); throw error;}
}

export async function beginWebsiteAccountPhoneVerification(
  phoneNumber: string, recaptchaContainerId: string
): Promise<PublicEventPhoneVerification> {
  const runtime = await getFirebaseRuntime();
  if (!runtime || !claimFirebaseConfigured) {
    throw new Error("Account verification is not configured for this build.");
  }
  return beginPhoneVerification(runtime, phoneNumber, recaptchaContainerId);
}

export async function beginPublicEventPhoneVerification(
  phoneNumber: string,
  recaptchaContainerId: string
): Promise<PublicEventPhoneVerification> {
  const runtime = await getFirebaseRuntime();
  if (!runtime || !(
    publicEventRegistrationFirebaseConfigured || publicFormsFirebaseConfigured
  )) {
    throw new Error("Website phone verification is not configured for this build.");
  }
  return beginPhoneVerification(runtime, phoneNumber, recaptchaContainerId);
}

/** Explicit account switching is shared by public guest surfaces. */
export const signOutGuestUser: typeof signOutClaimUser = () => signOutClaimUser();

/** Verification adds a contact to the current identity; it never signs in as another account. */
export async function verifyGuestEmail(uid: string, email: string, eventId: string,
  returnPath = `/events/${encodeURIComponent(eventId)}/`): Promise<void> {
  const runtime = await getFirebaseRuntime();
  if (!runtime) throw new Error("Authentication unavailable");
  const {verifyEmailOnCurrentAccount} = await import("./firebaseClaimAccountLinking");
  await verifyEmailOnCurrentAccount(runtime.auth, uid, email,
    new URL(returnPath, window.location.origin).href);
}

/** Reads the account again, and answers its email once the guest has confirmed one. */
export async function refreshGuestIdentity(uid: string): Promise<string | null> {
  const runtime = await getFirebaseRuntime();
  if (!runtime) throw new Error("Authentication unavailable");
  const user = runtime.auth.currentUser;
  if (!user || user.uid !== uid) throw new Error("Account changed");
  await user.reload();
  if (runtime.auth.currentUser?.uid !== uid) throw new Error("Account changed");
  await user.getIdToken(true);
  return user.emailVerified ? user.email : null;
}

export const beginSalesDemoPhoneVerification: typeof beginWebsiteAccountPhoneVerification = (phoneNumber, recaptchaContainerId) =>
  beginWebsiteAccountPhoneVerification(phoneNumber, recaptchaContainerId);
export const watchWebsiteAccountAuthState: typeof watchSalesDemoAuthState = (callback) => watchSalesDemoAuthState(callback);
export const signOutWebsiteAccount: typeof signOutClaimUser = () => signOutClaimUser();
