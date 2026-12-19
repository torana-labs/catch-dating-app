#!/usr/bin/env node
// Signs in as a Sales assistant's own Firebase account and prints its ID
// token, for `catch-admin run <sales action> --assistant-client ...`:
//
//   export CATCH_ADMIN_ASSISTANT_ID_TOKEN="$(node tool/firebase/assistant_id_token.mjs \
//     --uid <agent uid> --project <project id> --web-api-key <key>)"
//
// The Admin SDK mints a custom token with the application default
// credentials, and Google exchanges it for an ID token that lasts an hour. An
// account that is disabled or holds any role claim is refused: an assistant
// acts only through a delegation, never with an employee's authority.
import {pathToFileURL} from "node:url";
import {createFunctionsRequire} from "../lib/repo_paths.mjs";
import {exchangeCustomToken} from "../../packages/command-client/src/tokens.mjs";

export class AssistantSignInError extends Error {
  constructor(code, message) {
    super(message);
    this.code = code;
  }
}

export function parseArgs(argv) {
  const values = {};
  for (let index = 0; index < argv.length; index += 2) {
    const flag = argv[index];
    const value = argv[index + 1];
    if (!["--uid", "--project", "--web-api-key", "--service-account"]
      .includes(flag) || value === undefined || value.startsWith("--")) {
      throw new AssistantSignInError("ARGS",
        "Usage: assistant_id_token.mjs --uid <uid> --project <id> " +
          "--web-api-key <key> [--service-account <email>]");
    }
    values[flag.slice(2).replace(/-([a-z])/gu, (_m, c) => c.toUpperCase())] =
      value;
  }
  values.webApiKey ??= process.env.CATCH_ADMIN_WEB_API_KEY;
  values.project ??= process.env.CATCH_ADMIN_FIREBASE_PROJECT;
  if (!values.uid || !values.project || !values.webApiKey) {
    throw new AssistantSignInError("ARGS",
      "--uid, --project and --web-api-key (or CATCH_ADMIN_WEB_API_KEY) " +
        "are required.");
  }
  return values;
}

export async function mintAssistantIdToken({
  uid, project, webApiKey, serviceAccount,
  fetchImpl = globalThis.fetch,
  loadAdmin = () => createFunctionsRequire()("firebase-admin"),
}) {
  const admin = loadAdmin();
  const app = admin.initializeApp({
    credential: admin.credential.applicationDefault(),
    projectId: project,
    serviceAccountId: serviceAccount ?? `${project}@appspot.gserviceaccount.com`,
  }, `assistant-sign-in-${Date.now()}`);
  try {
    const user = await app.auth().getUser(uid);
    if (user.disabled ||
        Object.values(user.customClaims ?? {}).some((value) => value === true)) {
      throw new AssistantSignInError("NOT_AN_AGENT",
        "That account is disabled or holds a role. An assistant signs in " +
          "only as its own account with no roles.");
    }
    const customToken = await app.auth().createCustomToken(uid);
    return await exchangeCustomToken({fetchImpl, apiKey: webApiKey,
      customToken, fail: (stage, message) =>
        new AssistantSignInError("SIGN_IN_FAILED", `${stage}: ${message}`)});
  } finally {
    await app.delete();
  }
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? "").href) {
  try {
    process.stdout.write(
      `${await mintAssistantIdToken(parseArgs(process.argv.slice(2)))}\n`);
  } catch (error) {
    process.stderr.write(`${error.code ?? "ERROR"}: ${error.message}\n`);
    process.exitCode = 1;
  }
}
