import {
  AI_FALLBACK_MODEL_ID, type AiFallbackPolicy, readAiFallbackOverride,
  type ReadyAiFallbackPolicy, readyAiFallbackPolicy,
} from "../../../platform/commands/aiFallback/policy";

// askOutmore's own switch and limits (idea 3 of the owner's website
// review). It is ON by the owner's decision of 31 Dec 2026, which set the
// US$20 cap, the 90 days and a privacy-policy line, and asked for real answers
// to be read on dev first. aiFallbackPolicies/ask-outmore can lower or raise
// the numbers, or switch it off, without a deploy; switched off in code, it
// answers "off" and spends nothing. The website's button is
// askOutmoreEnabled in website/src/content/askOutmore.ts: release the
// Function first.
//
// It shares the try-it tools' model path and price book
// (platform/commands/aiFallback) and nothing of their budget: its months and
// days are counted under their own keys (ASK_OUTMORE_LEDGER).

/** What people asked, and how it ended (askOutmore writes it, Admin reads). */
export const ASK_OUTMORE_QUESTIONS = "askOutmoreQuestions";
/** Prefixes this feature's months and days in aiFallbackUsage. */
export const ASK_OUTMORE_LEDGER = "ask";
export const ASK_OUTMORE_POLICY_DOC = "ask-outmore";
/** How long a question is kept; the website says so before anyone asks. */
export const ASK_OUTMORE_KEEP_DAYS = 90;
/** Questions in one conversation. After that, a person answers. */
export const ASK_OUTMORE_CONVERSATION_LIMIT = 12;

export const ASK_OUTMORE_POLICY: AiFallbackPolicy = Object.freeze({
  schemaVersion: 1,
  enabled: true,
  modelId: AI_FALLBACK_MODEL_ID,
  // US$20 a month, apart from the try-it tools' US$50.
  monthlyCapMicros: 20_000_000,
  // Per network address: a phone network puts many hosts behind one.
  perUidDailyReads: 60,
  decisionId: "owner-go-live-list-2026-12-31-ask",
  // The policy's "Questions you ask on our website" line (content/legal.json).
  privacyNoticeRef: "website-legal-ask-outmore",
});

/** The policy in force, or null while off. Half switched on, it throws. */
export async function askOutmorePolicy(db: FirebaseFirestore.Firestore,
  policy: AiFallbackPolicy = ASK_OUTMORE_POLICY):
  Promise<ReadyAiFallbackPolicy | null> {
  if (!policy.enabled) return null;
  return readyAiFallbackPolicy(policy,
    await readAiFallbackOverride(db, ASK_OUTMORE_POLICY_DOC));
}
