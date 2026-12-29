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

/**
 * Puts typed answers into the option or group with that name, making the
 * group if there is none. Answers nobody mentions stay where they are.
 * Refuses, like the matcher, a sorting that contradicts itself.
 */
export function sortTypedAnswersInto(
  options: readonly TypedAnswerOption[],
  groups: readonly TypedAnswerGroup[],
  asked: ReadonlyArray<{name: string; answers: readonly string[]}>
): TypedAnswerGroup[] {
  const moved = new Set(asked.flatMap(({answers}) =>
    answers.map(typedAnswerKey)));
  const sorted = groups.map((group) => ({...group, answers:
    group.answers.filter((answer) => !moved.has(typedAnswerKey(answer)))}));
  const taken = new Set([...options.map((option) => option.optionId),
    ...groups.map((group) => group.groupId)]);
  for (const {name, answers} of asked) {
    const key = typedAnswerKey(name);
    const option = options.find((item) => typedAnswerKey(item.label) === key);
    let group = sorted.find((item) => option ?
      item.groupId === option.optionId : typedAnswerKey(item.label) === key);
    if (!group) {
      // An id that says nothing about the answer.
      let next = 1;
      while (taken.has(`typed_${next}`)) next++;
      const groupId = option?.optionId ?? `typed_${next}`;
      taken.add(groupId);
      group = {groupId, label: option?.label ?? name.trim(), answers: []};
      sorted.push(group);
    }
    const held = new Set(group.answers.map(typedAnswerKey));
    for (const answer of answers) {
      if (held.has(typedAnswerKey(answer))) continue;
      held.add(typedAnswerKey(answer));
      group.answers.push(answer.trim());
    }
  }
  const kept = sorted.filter((group) => group.answers.length > 0);
  typedAnswerMatcher(options, kept);
  return kept;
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
