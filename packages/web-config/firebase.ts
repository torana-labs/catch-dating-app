export interface FirebaseConfig {
  apiKey: string;
  authDomain: string;
  projectId: string;
  storageBucket: string;
  messagingSenderId: string;
  appId: string;
  measurementId?: string;
}

export const developmentFirebaseConfig: FirebaseConfig = {
  apiKey: "AIzaSyAl271K9YGiYZOEcNgoEwZiOQV0ydpWfrg",
  appId: "1:619661127800:web:b0673ad370947b2f077d8d",
  messagingSenderId: "619661127800",
  projectId: "catchdates-dev",
  authDomain: "catchdates-dev.firebaseapp.com",
  storageBucket: "catchdates-dev.firebasestorage.app",
  measurementId: "G-TCR62QJVH9",
};

// Firebase Hosting serves the sign-in helper pages (/__/auth/handler and
// /__/auth/iframe) on every custom domain. On one of the product's own hosts the
// page's host becomes authDomain, so the Google popup and the reCAPTCHA show the
// product's domain and the helper is same-origin. Every other host (localhost,
// *.web.app, the old domain) keeps the configured authDomain. Each product host
// must be an authorised redirect URI, https://<host>/__/auth/handler, on the
// project's Google OAuth web client.
export function withServingAuthDomain<T extends FirebaseConfig | null>(
  config: T,
  servingHost: string | undefined,
  productOrigins: readonly string[]
): T {
  if (!config || !servingHost) return config;
  const productHosts = productOrigins.map((origin) => new URL(origin).hostname);
  return productHosts.includes(servingHost) ? {...config, authDomain: servingHost} : config;
}

// Callers explicitly choose whether development fallback is permitted. Never
// read import.meta.env here: each deployed surface supplies its own environment.
export function firebaseConfigFromEnvironment(
  env: Record<string, unknown>,
  fallback?: FirebaseConfig
): FirebaseConfig | null {
  const value = (key: string, defaultValue?: string) =>
    typeof env[key] === "string" && env[key] ? env[key] as string : defaultValue;
  const apiKey = value("VITE_FIREBASE_API_KEY", fallback?.apiKey);
  const authDomain = value("VITE_FIREBASE_AUTH_DOMAIN", fallback?.authDomain);
  const projectId = value("VITE_FIREBASE_PROJECT_ID", fallback?.projectId);
  const storageBucket = value("VITE_FIREBASE_STORAGE_BUCKET", fallback?.storageBucket);
  const messagingSenderId = value("VITE_FIREBASE_MESSAGING_SENDER_ID", fallback?.messagingSenderId);
  const appId = value("VITE_FIREBASE_APP_ID", fallback?.appId);
  if (!apiKey || !authDomain || !projectId || !storageBucket || !messagingSenderId || !appId) return null;
  return {
    apiKey, authDomain, projectId, storageBucket, messagingSenderId, appId,
    measurementId: value("VITE_FIREBASE_MEASUREMENT_ID", fallback?.measurementId),
  };
}

/**
 * A request without its empty fields. Firebase's own client sends a field set
 * to undefined as null, and a contract that lets a field be left out refuses
 * null, so every request to a Function goes through this first.
 */
export function withoutEmptyFields<T>(value: T): T {
  if (Array.isArray(value)) return value.map(withoutEmptyFields) as T;
  if (!value || Object.getPrototypeOf(value) !== Object.prototype) return value;
  return Object.fromEntries(Object.entries(value)
    .filter(([, field]) => field !== undefined)
    .map(([key, field]) => [key, withoutEmptyFields(field)])) as T;
}
