const maxPrefix = 20;
const maxTokens = 300;

/** Lower-case words, split wherever a letter or digit isn't. */
function words(value: string): string[] {
  return value.toLowerCase().split(/[^\p{L}\p{N}]+/u).filter(Boolean);
}

/** Phone numbers in a line, digits only: "+91 98123 45678" is "919812345678". */
function phones(value: string): string[] {
  return (value.match(/\+?\d[\d ()-]{6,}\d/gu) ?? []).map((entry) => entry.replace(/\D/gu, "")).filter((digits) => digits.length >= 8);
}

/**
 * What finds an inbox item: every word's beginnings, and a phone number from
 * its tenth-last digit on. Firestore can't search text, so a search matches
 * one of these exactly and checks the rest of its words in memory.
 */
export function searchTokens(parts: ReadonlyArray<string | null>): string[] {
  const tokens = new Set<string>();
  const text = parts.filter((part): part is string => Boolean(part));
  for (const part of text) {
    for (const digits of phones(part)) {
      const local = digits.slice(-10);
      tokens.add(digits);
      for (let length = 5; length <= local.length; length += 1) tokens.add(local.slice(0, length));
    }
  }
  for (const word of text.flatMap(words)) {
    for (let length = 2; length <= Math.min(word.length, maxPrefix); length += 1) tokens.add(word.slice(0, length));
  }
  return [...tokens].slice(0, maxTokens);
}

/** The tokens every match must carry, longest first; none when there is too little to search by. */
export function searchTerms(query: string): string[] {
  const digits = query.replace(/\D/gu, "");
  if (digits.length >= 5 && /^[\d\s()+-]+$/u.test(query)) return [digits.length > 10 ? digits : digits.slice(0, 10)];
  return [...new Set(words(query).filter((word) => word.length >= 2).map((word) => word.slice(0, maxPrefix)))]
    .sort((left, right) => right.length - left.length);
}
