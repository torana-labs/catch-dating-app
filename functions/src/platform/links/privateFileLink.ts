import {File, GenerateSignedPostPolicyV4Options, SignedPostPolicyV4Output,
  Storage} from "@google-cloud/storage";
import {GoogleAuth, Impersonated} from "google-auth-library";
import {fromOutside} from "../callables/outsideService";
import {runtimeProjectId} from "../services/secretVersionReference";

/**
 * Links to private files.
 *
 * Google needs an account to sign each one. The account most Functions run as
 * can't sign, and must not: it can do nearly anything. So it asks one of two
 * accounts that can do almost nothing else, one that reads files and one that
 * adds them (tool/firebase/form_upload_identity.mjs sets them up).
 *
 * Make every private link here. Asking a file for one directly fails in
 * production and works in every test.
 */
type LinkAccount = "catch-form-review" | "catch-form-upload";

/** Signs [payload] as [email] and returns the signature in base64. */
export type SignAs = (email: string, payload: string) => Promise<string>;

const signThroughGoogle: SignAs = async (email, payload) => {
  const sourceClient = await new GoogleAuth({
    scopes: ["https://www.googleapis.com/auth/cloud-platform"]}).getClient();
  const {signedBlob} = await new Impersonated({sourceClient,
    targetPrincipal: email, targetScopes: []}).sign(payload);
  return signedBlob;
};

/** The same file, with [account] signing its links. Test fakes pass through. */
function signedBy(account: LinkAccount, file: File, signAs: SignAs): File {
  if (!(file instanceof File)) return file;
  const projectId = runtimeProjectId();
  if (!projectId) throw new Error("No project to sign a file link for.");
  const email = `${account}@${projectId}.iam.gserviceaccount.com`;
  const storage = new Storage({projectId});
  Object.assign(storage.authClient, {
    getCredentials: async () => ({client_email: email}),
    sign: (payload: string) => signAs(email, payload),
  });
  return storage.bucket(file.bucket.name).file(file.name);
}

/** A link anyone holding it can read [file] with, until [expiresAtMillis]. */
export async function privateFileLink(file: File, expiresAtMillis: number,
  signAs: SignAs = signThroughGoogle): Promise<string> {
  return fromOutside("File storage", async () => {
    const [url] = await signedBy("catch-form-review", file, signAs)
      .getSignedUrl({action: "read", expires: expiresAtMillis});
    return url;
  });
}

/** A form a browser can add exactly the described file with. */
export async function privateUploadForm(file: File,
  options: GenerateSignedPostPolicyV4Options,
  signAs: SignAs = signThroughGoogle): Promise<SignedPostPolicyV4Output> {
  return fromOutside("File storage", async () => {
    const [form] = await signedBy("catch-form-upload", file, signAs)
      .generateSignedPostPolicyV4(options);
    return form;
  });
}
