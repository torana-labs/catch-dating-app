import {hash} from "../salesIntelligence/model";

// The exact message an approval binds. A draft is built from approved
// clauses and never changes; a reviewer's own wording is kept beside it with
// its own hash. Approval, the queue entry and the hand-out all use whichever
// is current, so changing the words always means approving them again.

export interface OutreachWording {
  subject: string | null;
  text: string;
  contentHash: string;
}

export interface OutreachEdit extends OutreachWording {
  editedAt: string;
  editedBy: string;
}

export const outreachWordingHash = (subject: string | null, text: string) =>
  hash({subject, text});

type Stored = FirebaseFirestore.DocumentData | undefined;

/**
 * The message as it would go out, or null when the stored words no longer
 * match the hash an approval would bind.
 */
export function outreachWording(stored: Stored): OutreachWording | null {
  const wording = (stored?.edit ?? stored?.draft) as
    Partial<OutreachWording> | undefined;
  if (typeof wording?.text !== "string" ||
      typeof wording.contentHash !== "string") return null;
  const subject = wording.subject ?? null;
  if (outreachWordingHash(subject, wording.text) !== wording.contentHash) {
    return null;
  }
  return {subject, text: wording.text, contentHash: wording.contentHash};
}

/** A public Instagram handle, compared the way the profile treats it. */
export function sameHandle(left: string | null | undefined,
  right: string | null | undefined): boolean {
  const plain = (value: string | null | undefined) =>
    (value ?? "").trim().replace(/^@/u, "").toLowerCase();
  return plain(left) === plain(right);
}
