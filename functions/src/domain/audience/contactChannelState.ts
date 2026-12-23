import * as crypto from "node:crypto";

function sha256(value: crypto.BinaryLike): string {
  return crypto.createHash("sha256").update(value).digest("hex");
}

/** Organizer/contact endpoint suppression record id. */
export function organizerContactChannelStateId(
  organizerId: string,
  contactId: string
): string {
  return `occs_${sha256(`${organizerId}|${contactId}|whatsapp`)
    .slice(0, 48)}`;
}
