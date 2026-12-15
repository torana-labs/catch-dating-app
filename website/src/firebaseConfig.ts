import {brand} from "@catch/brand";
import {
  developmentFirebaseConfig, firebaseConfigFromEnvironment, withServingAuthDomain,
} from "@catch/web-config/firebase";
export type {FirebaseConfig} from "@catch/web-config/firebase";

// On the website's own hosts, sign-in runs through that host's /__/auth/ pages.
export const firebaseConfig = withServingAuthDomain(
  firebaseConfigFromEnvironment(import.meta.env) ?? (import.meta.env.DEV ? developmentFirebaseConfig : null),
  globalThis.location?.hostname,
  [brand.web.origin, brand.web.wwwOrigin],
);
export const appCheckSiteKey = import.meta.env.VITE_WEBSITE_APPCHECK_SITE_KEY;

export const claimFirebaseConfigured = Boolean(
  firebaseConfig && appCheckSiteKey
);
export const publicReviewsFirebaseConfigured = Boolean(
  firebaseConfig && appCheckSiteKey
);
export const publicAnalyticsFirebaseConfigured = Boolean(
  firebaseConfig && appCheckSiteKey
);
export const publicEventRegistrationFirebaseConfigured = Boolean(
  firebaseConfig && appCheckSiteKey
);
export const eventRuntimeFirebaseConfigured = Boolean(
  firebaseConfig && appCheckSiteKey
);
export const publicFormsFirebaseConfigured = Boolean(
  firebaseConfig && appCheckSiteKey
);
