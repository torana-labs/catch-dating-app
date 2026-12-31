// Fetches the one file a guest sent, from WhatsApp, with the wedding's own
// number. It stays in memory for the read that follows.

import type {OrganizerSenderConnectionDocument} from
  "../../../../platform/generated/firestoreAdminTypes";
import {metaWhatsappGraphVersion, OrganizerTokenStore} from
  "../../../../platform/delivery/organizerWhatsappProvider";
import type {AiReadAttachment} from
  "../../../../platform/commands/aiFallback/runner";

const MAX_BYTES = 4 * 1024 * 1024;
const TIMEOUT_MS = 15_000;
/** Where WhatsApp serves media. The token goes nowhere else. */
const MEDIA_HOST = "lookaside.fbsbx.com";

const SIGNATURES: Record<string, (bytes: Buffer) => boolean> = {
  "image/jpeg": (bytes) => bytes.subarray(0, 3).toString("hex") === "ffd8ff",
  "image/png": (bytes) =>
    bytes.subarray(0, 8).toString("hex") === "89504e470d0a1a0a",
  "image/webp": (bytes) => bytes.toString("latin1", 0, 4) === "RIFF" &&
    bytes.toString("latin1", 8, 12) === "WEBP",
  "application/pdf": (bytes) => bytes.toString("latin1", 0, 5) === "%PDF-",
};

/** A photo or PDF, the kinds a ticket comes as. */
export const isTicketFile = (mimeType: string): boolean =>
  Object.hasOwn(SIGNATURES, mimeType);

export interface TicketFileDeps {
  fetchImpl: typeof fetch;
  tokenStore: Pick<OrganizerTokenStore, "accessBound">;
  graphVersion: () => string;
}

export const defaultTicketFileDeps: TicketFileDeps = {
  fetchImpl: (...args) => fetch(...args),
  tokenStore: new OrganizerTokenStore(),
  graphVersion: () => metaWhatsappGraphVersion.value(),
};

/** The file, or an error that says nothing about its content. */
export async function fetchTicketFile(db: FirebaseFirestore.Firestore,
  ref: {organizerId: string; connectionId: string; mediaId: string;
    mimeType: string}, deps: TicketFileDeps = defaultTicketFileDeps):
  Promise<AiReadAttachment> {
  const connection = (await db.collection("organizerSenderConnections")
    .doc(ref.connectionId).get()).data() as
      OrganizerSenderConnectionDocument | undefined;
  if (!connection || connection.organizerId !== ref.organizerId ||
      connection.status !== "active" || !connection.phoneNumberId ||
      !connection.secretVersionResource || !/^[0-9]{1,32}$/u.test(ref.mediaId)) {
    throw new Error("The wedding's WhatsApp number is not ready.");
  }
  const accessToken = await deps.tokenStore.accessBound({
    versionResource: connection.secretVersionResource,
    organizerId: ref.organizerId, connectionId: ref.connectionId});
  const get = async (url: string) => {
    const response = await deps.fetchImpl(url, {redirect: "error",
      headers: {Authorization: `Bearer ${accessToken}`},
      signal: AbortSignal.timeout(TIMEOUT_MS)});
    if (!response.ok) {
      throw new Error(`WhatsApp media failed with HTTP ${response.status}`);
    }
    return response;
  };
  const found = await (await get(`https://graph.facebook.com/${
    deps.graphVersion()}/${ref.mediaId}?phone_number_id=${
    connection.phoneNumberId}`)).json() as
      {url?: unknown; file_size?: unknown};
  const url = typeof found.url === "string" ? new URL(found.url) : null;
  if (!url || url.protocol !== "https:" || url.hostname !== MEDIA_HOST ||
      Number(found.file_size ?? 0) > MAX_BYTES) {
    throw new Error("WhatsApp media is not one readable file.");
  }
  const bytes = await boundedBytes(await get(url.toString()));
  if (!SIGNATURES[ref.mimeType]?.(bytes)) {
    throw new Error("WhatsApp media is not the type it says.");
  }
  return {mediaType: ref.mimeType, base64: bytes.toString("base64")};
}

async function boundedBytes(response: Response): Promise<Buffer> {
  const chunks: Uint8Array[] = [];
  let size = 0;
  for await (const chunk of response.body ?? []) {
    size += chunk.byteLength;
    if (size > MAX_BYTES) throw new Error("WhatsApp media is too large.");
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}
