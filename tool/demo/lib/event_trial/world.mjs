// Where a trial runs: the dev project or the local emulators, the made-up
// people in it, and how they call the backend. Nothing here can reach any
// other project.
import {randomBytes} from "node:crypto";
import fs from "node:fs";
import {exchangeAppCheckDebugToken, exchangeCustomToken} from "../../../../packages/command-client/src/tokens.mjs";
import {CallableTransport} from "../../../../packages/command-client/src/transport.mjs";
import {parseFirebaseWebConfig} from "../../../firebase/storage_rules_firestore_iam.mjs";
import {readFirebaseProjectAliases} from "../../../lib/firebase_project.mjs";
import {createFunctionsRequire, fromRepo} from "../../../lib/repo_paths.mjs";

export const REGION = "asia-south1";
export const DEV_PROJECT = "catchdates-dev";
export const EMULATOR_PROJECT = "demo-catch";
const EMULATOR = {auth: "127.0.0.1:9099", firestore: "127.0.0.1:8080", storage: "127.0.0.1:9199", functions: "127.0.0.1:5001"};

export class TrialError extends Error {}

export const newId = (what) => `${what}-${randomBytes(12).toString("hex")}`;
export const sleep = (millis) => new Promise((resolve) => setTimeout(resolve, millis));

/** Runs [work] over [items], a few at a time, keeping their order. */
export async function each(items, work, atOnce = 6) {
  const results = new Array(items.length);
  let next = 0;
  await Promise.all(Array.from({length: Math.min(atOnce, items.length)}, async () => {
    while (next < items.length) {
      const index = next++;
      results[index] = await work(items[index], index);
    }
  }));
  return results;
}

/** The only two places a trial may run. */
export function targetFor({emulator}, aliases = readFirebaseProjectAliases()) {
  if (emulator) {
    return {emulator: true, projectId: EMULATOR_PROJECT, bucket: `${EMULATOR_PROJECT}.appspot.com`,
      functions: `http://${EMULATOR.functions}/${EMULATOR_PROJECT}/${REGION}`, storage: `http://${EMULATOR.storage}`};
  }
  if (aliases.dev !== DEV_PROJECT || aliases.prod === DEV_PROJECT) {
    throw new TrialError(`The dev project isn't ${DEV_PROJECT} in .firebaserc, so nothing was run.`);
  }
  const config = parseFirebaseWebConfig(fs.readFileSync(fromRepo("firebase", "dev", "web", "firebase-messaging-sw.js"), "utf8"));
  if (config.projectId !== DEV_PROJECT) throw new TrialError("The dev web settings name another project, so nothing was run.");
  return {emulator: false, projectId: DEV_PROJECT, bucket: config.storageBucket, config,
    functions: `https://${REGION}-${DEV_PROJECT}.cloudfunctions.net`, storage: "https://firebasestorage.googleapis.com"};
}

/** The dev account that signs test people in. */
const signerOf = (projectId) => [projectId, "appspot.gserviceaccount.com"].join("@");

/** Opens the Admin SDK on [target], with the login already on this computer. */
export function openAdmin(target) {
  if (target.emulator) {
    process.env.FIREBASE_AUTH_EMULATOR_HOST = EMULATOR.auth;
    process.env.FIRESTORE_EMULATOR_HOST = EMULATOR.firestore;
    process.env.FIREBASE_STORAGE_EMULATOR_HOST = EMULATOR.storage;
  } else if (Object.keys(process.env).some((name) => name.endsWith("_EMULATOR_HOST") && process.env[name])) {
    throw new TrialError("An emulator is set in this Terminal window. Open a new window, then run this again.");
  }
  // A person's own login has to say which project its calls count against.
  if (!target.emulator) process.env.GOOGLE_CLOUD_QUOTA_PROJECT = target.projectId;
  const admin = createFunctionsRequire()("firebase-admin");
  admin.initializeApp({projectId: target.projectId, storageBucket: target.bucket,
    ...(target.emulator ? {} : {credential: admin.credential.applicationDefault(), serviceAccountId: signerOf(target.projectId)})});
  return {admin, db: admin.firestore(), auth: admin.auth(), bucket: admin.storage().bucket()};
}

/** An App Check token: from a registered debug token if there is one, or minted with the Admin SDK. */
async function appCheckToken({admin}, target, env) {
  if (target.emulator) return "emulator";
  const {apiKey, appId, messagingSenderId} = target.config;
  if (env.FIREBASE_APP_CHECK_DEBUG_TOKEN) {
    return exchangeAppCheckDebugToken({fetchImpl: fetch, apiKey, appId, projectNumber: messagingSenderId, debugToken: env.FIREBASE_APP_CHECK_DEBUG_TOKEN});
  }
  return (await admin.appCheck().createToken(appId)).token;
}

/** Says what to do about a login that can't run a trial. */
export function loginHelp(message) {
  if (/default credentials|invalid_grant|invalid_rapt|reauth/iu.test(message)) {
    return "This computer has no fresh Google login. Run: gcloud auth application-default login";
  }
  if (/signBlob|iam\.serviceAccounts/iu.test(message)) {
    return `This Google login may not sign test people in. On ${DEV_PROJECT} it needs the role "Service Account Token Creator". An owner can give it, then wait two minutes:\n` +
      `      gcloud iam service-accounts add-iam-policy-binding ${signerOf(DEV_PROJECT)} --project ${DEV_PROJECT} ` +
      `--role roles/iam.serviceAccountTokenCreator --member "user:$(gcloud config get-value account)"`;
  }
  if (/app.?check/iu.test(message)) {
    return "App Check refused the token. Set FIREBASE_APP_CHECK_DEBUG_TOKEN to a debug token registered for the dev web app.";
  }
  return null;
}

/** Signs made-up people in and makes their calls. */
export async function openDoor(tools, target, {env = process.env, say = () => {}} = {}) {
  const appCheck = await appCheckToken(tools, target, env);
  const idTokens = new Map();
  const retried = [];
  const signIn = async ({uid}) => {
    // ID tokens last an hour, and a trial is over well before that.
    if (!idTokens.has(uid)) {
      idTokens.set(uid, (async () => {
        const customToken = await tools.auth.createCustomToken(uid);
        if (!target.emulator) return exchangeCustomToken({fetchImpl: fetch, apiKey: target.config.apiKey, customToken});
        const response = await fetch(`http://${EMULATOR.auth}/identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=emulator`,
          {method: "POST", headers: {"content-type": "application/json"}, body: JSON.stringify({token: customToken, returnSecureToken: true})});
        return (await response.json()).idToken;
      })());
    }
    return idTokens.get(uid);
  };
  const call = async (name, person, payload) => {
    const transport = new CallableTransport({baseUrl: target.functions, idToken: await signIn(person), appCheckToken: appCheck, timeoutMs: 120_000});
    for (let attempt = 1; ; attempt++) {
      try {
        return await transport.invoke(name, payload);
      } catch (error) {
        const status = error.details?.remoteStatus;
        // Limits are per person per minute; a trial makes one host do a day's work at once.
        if (status === "RESOURCE_EXHAUSTED" && attempt < 6) {
          say(`   waiting out the per-minute limit on ${name}`);
          await sleep(60_000 - Date.now() % 60_000 + 500);
          continue;
        }
        // Two changes met; the apps send the same request again too. The local
        // database gives up on a lock as INTERNAL, which on dev is a failure.
        if (["ABORTED", "UNAVAILABLE", ...(target.emulator ? ["INTERNAL"] : [])].includes(status) && attempt < 4) {
          retried.push(name);
          await sleep(1000 * attempt);
          continue;
        }
        throw new TrialError(`${name}: ${status ?? error.code}: ${error.message}`, {cause: error});
      }
    }
  };
  /** Calls a web address of ours that isn't a callable, such as the assistant's. */
  const page = async (name, method, path, {query, body, headers} = {}) => {
    const url = new URL(`${target.functions}/${name}${path}`);
    for (const [key, value] of Object.entries(query ?? {})) url.searchParams.set(key, value);
    const response = await fetch(url, {method, redirect: "manual", headers: {...(body ? {"content-type": "application/json"} : {}), ...headers},
      ...(body ? {body: JSON.stringify(body)} : {})});
    const text = await response.text();
    let parsed = null;
    try {
      parsed = JSON.parse(text);
    } catch {
      // Redirects and pages have no JSON.
    }
    return {status: response.status, location: response.headers.get("location"), body: parsed};
  };
  /** Uploads a picture as the person's own app does, so the Storage rules decide. */
  const upload = async (person, path, bytes) => {
    const boundary = newId("part");
    const head = `--${boundary}\r\nContent-Type: application/json; charset=utf-8\r\n\r\n` +
      `${JSON.stringify({name: path, contentType: "image/jpeg", metadata: {uploaderUid: person.uid}})}\r\n--${boundary}\r\nContent-Type: image/jpeg\r\n\r\n`;
    const response = await fetch(`${target.storage}/v0/b/${target.bucket}/o?name=${encodeURIComponent(path)}`, {method: "POST",
      headers: {"authorization": `Firebase ${await signIn(person)}`, "x-firebase-appcheck": appCheck, "x-goog-upload-protocol": "multipart",
        "content-type": `multipart/related; boundary=${boundary}`},
      body: Buffer.concat([Buffer.from(head), bytes, Buffer.from(`\r\n--${boundary}--\r\n`)])});
    if (!response.ok) throw new TrialError(`The photo upload was refused: HTTP ${response.status}`);
  };
  return {call, page, upload, retried};
}
