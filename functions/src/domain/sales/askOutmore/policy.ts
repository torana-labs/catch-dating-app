import {
  AI_FALLBACK_MODEL_ID, type AiFallbackPolicy, readAiFallbackOverride,
  type ReadyAiFallbackPolicy, readyAiFallbackPolicy,
} from "../../../platform/commands/aiFallback/policy";

// askOutmore's own switch and limits (idea 3 of the owner's website
// review). It is OFF: askOutmore answers "off" and spends nothing. Switching
// on is a code change that sets enabled, names the owner's decision and the
// published privacy-policy line, and turns the website's button on
// (askOutmoreEnabled in website/src/content/askOutmore.ts) after the Function
// is live. aiFallbackPolicies/ask-outmore can then lower or raise the numbers,
// or switch it off, without a deploy.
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
  enabled: false,
  modelId: AI_FALLBACK_MODEL_ID,
  // US$20 a month, apart from the try-it tools' US$50.
  monthlyCapMicros: 20_000_000,
  // Per network address: a phone network puts many hosts behind one.
  perUidDailyReads: 60,
  decisionId: null,
  privacyNoticeRef: null,
});

/** The policy in force, or null while off. Half switched on, it throws. */
export async function askOutmorePolicy(db: FirebaseFirestore.Firestore,
  policy: AiFallbackPolicy = ASK_OUTMORE_POLICY):
  Promise<ReadyAiFallbackPolicy | null> {
  if (!policy.enabled) return null;
  return readyAiFallbackPolicy(policy,
    await readAiFallbackOverride(db, ASK_OUTMORE_POLICY_DOC));
}
