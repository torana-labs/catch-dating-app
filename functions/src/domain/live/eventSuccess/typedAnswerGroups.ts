// A choice question can offer "Other" with room to type. Typed answers count
// towards groups only once the organizer has said which of them mean the same
// thing. An assistant may suggest the sorting; nothing here guesses it.

/** Typed answers the organizer confirmed as meaning one thing. */
export interface TypedAnswerGroup {
  /** One of the question's own option ids, or a new id for a new group. */
  groupId: string;
  label: string;
  answers: string[];
}

export interface TypedAnswerOption {
  optionId: string;
  label: string;
}

/** One typed answer nobody has sorted yet, and how many guests gave it. */
export interface UnsortedTypedAnswer {
  answer: string;
  guestCount: number;
}

/** The engine compares at most this many values for one question. */
const MAX_VALUES = 40;
/** Keeps a rule well inside what one plan document can hold. */
const MAX_TYPED_ANSWERS = 500;

/** The same words typed with other capitals, accents, marks or spacing. */
export function typedAnswerKey(answer: string): string {
  return answer.normalize("NFKD")
    // Accents on Latin letters only: in other scripts marks are vowels.
    .replace(/(\p{Script=Latin})\p{Mn}+/gu, "$1")
    .normalize("NFC").toLowerCase()
    .replace(/['’.]/gu, "")
    .replace(/[^\p{L}\p{M}\p{N}+#]+/gu, " ").trim();
}

/**
 * Works out which option or confirmed group a typed answer belongs to. It
 * returns null for an answer the organizer has not sorted, so that guest is
 * reported as having no answer to use. Refuses a sorting that contradicts
 * itself.
 */
export function typedAnswerMatcher(
  options: readonly TypedAnswerOption[],
  groups: readonly TypedAnswerGroup[]
): (answer: string) => string | null {
  const optionIds = new Set(options.map((option) => option.optionId));
  const added = new Set<string>();
  const byKey = new Map<string, string>();
  const claim = (answer: string, id: string) => {
    const key = typedAnswerKey(answer);
    if (!key) throw new Error("A typed answer group has an empty answer.");
    const holder = byKey.get(key);
    if (holder !== undefined && holder !== id) {
      throw new Error(`"${answer}" is in two typed answer groups.`);
    }
    byKey.set(key, id);
  };
  for (const {optionId, label} of options) claim(label, optionId);
  for (const {groupId, label, answers} of groups) {
    if (added.has(groupId)) throw new Error("A typed answer group repeats.");
    added.add(groupId);
    // A new group's name counts as one of its answers.
    if (!optionIds.has(groupId)) claim(label, groupId);
    for (const answer of answers) claim(answer, groupId);
  }
  if (groups.reduce((sum, group) => sum + group.answers.length, 0) >
      MAX_TYPED_ANSWERS) {
    throw new Error(`Sort at most ${MAX_TYPED_ANSWERS} typed answers.`);
  }
  if (new Set([...optionIds, ...added]).size > MAX_VALUES) {
    throw new Error(`Use at most ${MAX_VALUES} choices and groups.`);
  }
  return (answer) => byKey.get(typedAnswerKey(answer)) ?? null;
}

/** The typed answers still to sort, most common first. */
export function unsortedTypedAnswers(
  answers: readonly string[],
  matches: (answer: string) => string | null
): UnsortedTypedAnswer[] {
  const found = new Map<string, UnsortedTypedAnswer>();
  for (const answer of answers) {
    const key = typedAnswerKey(answer);
    if (!key || matches(answer) !== null) continue;
    const seen = found.get(key);
    if (seen) seen.guestCount++;
    else found.set(key, {answer: answer.trim(), guestCount: 1});
  }
  return [...found.values()].sort((a, b) => b.guestCount - a.guestCount ||
    a.answer.localeCompare(b.answer, "en"));
}
