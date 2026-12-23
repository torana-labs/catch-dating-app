import {createCipheriv, createDecipheriv, createHmac, timingSafeEqual} from
  "node:crypto";

// A person's id as an agent sees it. A contact's own id can be worked out
// from the phone number or email it was made from, by trying every number,
// so it never leaves: this one is encrypted, and only the door can open it.
// The same person keeps the same id for every agent of one organizer.

const TAG_BYTES = 16;

export interface PersonIds {
  seal(contactId: string): string;
  /** The contact behind an id this organizer's agent was given, or null. */
  open(personId: string): string | null;
}

export function personIds(secret: string, organizerId: string): PersonIds {
  if (secret.length < 32) throw new Error("The person id secret is too short.");
  const key = (use: string) => createHmac("sha256", secret)
    .update(`agent-person-id|${use}|${organizerId}`).digest();
  const encryptKey = key("encrypt");
  const tagKey = key("tag");
  // The tag is both the check and the counter block, as in AES-SIV.
  const tagOf = (contactId: string) => createHmac("sha256", tagKey)
    .update(contactId).digest().subarray(0, TAG_BYTES);
  return {
    seal: (contactId) => {
      const tag = tagOf(contactId);
      const cipher = createCipheriv("aes-256-ctr", encryptKey, tag);
      return "p_" + Buffer.concat([tag, cipher.update(contactId, "utf8"),
        cipher.final()]).toString("base64url");
    },
    open: (personId) => {
      if (!/^p_[A-Za-z0-9_-]{24,}$/u.test(personId)) return null;
      const bytes = Buffer.from(personId.slice(2), "base64url");
      const tag = bytes.subarray(0, TAG_BYTES);
      const decipher = createDecipheriv("aes-256-ctr", encryptKey, tag);
      const contactId = Buffer.concat([
        decipher.update(bytes.subarray(TAG_BYTES)), decipher.final()])
        .toString("utf8");
      return timingSafeEqual(tagOf(contactId), tag) ? contactId : null;
    },
  };
}
