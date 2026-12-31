import {BRAND} from "../../../platform/generated/brand";
import {askOutmorePassages, type AskOutmorePassage} from
  "../../../platform/generated/askOutmorePassages";

// Finds the published passages a question is about, without a model: plain
// word matching (BM25) over the website's own text. What it returns is all
// the model sees, and all an answer may cite.

/** Fills a passage's {{brand.*}} tokens, which the website's text uses too. */
function branded(text: string): string {
  return text.replace(/\{\{brand\.([A-Za-z.]+)\}\}/gu, (_token, path) =>
    String((path as string).split(".").reduce<unknown>((value, key) =>
      (value as Record<string, unknown>)[key], BRAND)));
}

/** Every published passage, as a visitor reads it. */
export const publishedPassages: readonly AskOutmorePassage[] =
  askOutmorePassages.map((passage) => ({...passage,
    page: branded(passage.page), heading: branded(passage.heading),
    text: branded(passage.text)}));

const K1 = 1.2;
const B = 0.6;
/** A word in the heading says what the passage is about. */
const HEADING_WEIGHT = 2.5;
/** The page the visitor is on is a little likelier to be what they mean. */
const SAME_PAGE = 1.7;
/**
 * The page that owns a subject, over the many that mention it in passing: a
 * question about money is answered from the pricing page itself.
 */
const OWNERS: Readonly<Record<string, string>> = {fee: "/pricing/",
  trial: "/pricing/", founding: "/pricing/", wedding: "/weddings/",
  refund: "/refunds/"};
const OWNER = 1.6;
const MAX_PASSAGES = 8;
/** Under the shared reader's 20 KB, with room for the question. */
const MAX_BYTES = 9_000;
/** A question sharing less than this with every page isn't answered there. */
const MIN_SCORE = 2.2;

const STOP = new Set(("a an and any are as at be been but by can could did do " +
  "does for from get give had has have how i if in into is it its just like " +
  "may me my need no not of on one or our out please should so some tell that " +
  "the their them then there they this to us use using want was we what when " +
  "where which who why will with work works would you your outmore " +
  "much many also really very more less than only " +
  "hi hello hey thanks thank kya hai").split(" "));

/** Words hosts use for what the pages call something else. */
const SAME_WORD: Record<string, string> = Object.fromEntries(Object.entries({
  fee: "price pricing cost charge commission percent percentage rate pay",
  trial: "trials",
  app: "apps download install",
  guest: "attendee customer participant people",
  pair: "match matched introduce introduction",
  event: "night evening gathering",
  message: "whatsapp text sms notify notification remind reminder",
  page: "website site profile link",
  import: "migrate transfer move bring upload csv excel spreadsheet sheet",
  waitlist: "waiting queue",
  refund: "cancel cancellation canceled cancelled",
  payout: "settlement settle payouts",
  form: "questionnaire survey application apply",
  assistant: "ai agent chatgpt bot mcp connector",
  demo: "practice rehearse rehearsal try sample",
  checkin: "door entry scan qr",
  wedding: "shaadi marriage sangeet",
  host: "organizer organiser",
  founding: "founder early",
  cap: "maximum max limit",
  free: "nothing",
}).flatMap(([word, others]) => others.split(" ").map((other) => [other, word])));

function stem(word: string): string {
  if (word.length > 5 && word.endsWith("ies")) return `${word.slice(0, -3)}y`;
  if (word.length > 5 && word.endsWith("ing")) return word.slice(0, -3);
  if (word.length > 4 && word.endsWith("es") && !word.endsWith("ees")) {
    return word.slice(0, -1);
  }
  return word.length > 3 && word.endsWith("s") && !word.endsWith("ss") ?
    word.slice(0, -1) : word;
}

/** The words a text is matched by. */
export function searchWords(text: string): string[] {
  const words = text.toLowerCase().normalize("NFKC").replace(/[’']/gu, "")
    .replace(/check[\s-]?in/gu, "checkin").replace(/wait[\s-]list/gu, "waitlist")
    .match(/[\p{L}\p{N}]+/gu) ?? [];
  return words.filter((word) => !STOP.has(word) && word.length > 1)
    .map((word) => {
      const plain = stem(word);
      const same = SAME_WORD[word] ?? SAME_WORD[plain] ?? plain;
      return stem(same);
    });
}

interface Entry {
  passage: AskOutmorePassage;
  counts: Map<string, number>;
  length: number;
}

interface Index {
  entries: Entry[];
  average: number;
  seenIn: Map<string, number>;
}

function buildIndex(passages: readonly AskOutmorePassage[]): Index {
  const seenIn = new Map<string, number>();
  const entries = passages.map((passage) => {
    const counts = new Map<string, number>();
    const add = (text: string, weight: number) => {
      for (const word of searchWords(text)) {
        counts.set(word, (counts.get(word) ?? 0) + weight);
      }
    };
    add(passage.text, 1);
    add(`${passage.page} ${passage.heading}`, HEADING_WEIGHT);
    for (const word of counts.keys()) {
      seenIn.set(word, (seenIn.get(word) ?? 0) + 1);
    }
    return {passage, counts, length: searchWords(passage.text).length};
  });
  return {entries, seenIn, average: entries.reduce((sum, entry) =>
    sum + entry.length, 0) / Math.max(1, entries.length)};
}

let published: Index | null = null;

/** The path a passage is on, without the band it jumps to. */
const pageOf = (path: string) => path.split("#")[0];

/**
 * The passages a question is about, best first; none when no page covers it.
 * Earlier questions count for half, so "and for a venue?" still finds the fee.
 */
export function findPassages(question: string, options: {
  earlier?: readonly string[]; path?: string;
  passages?: readonly AskOutmorePassage[]} = {}): AskOutmorePassage[] {
  const index = options.passages ? buildIndex(options.passages) :
    published ??= buildIndex(publishedPassages);
  const weights = new Map<string, number>();
  for (const word of new Set(searchWords((options.earlier ?? []).join(" ")))) {
    weights.set(word, 0.5);
  }
  const asked = new Set(searchWords(question));
  for (const word of asked) weights.set(word, 1);
  const owners = new Set([...asked].map((word) => OWNERS[word]));
  const boost = (path: string) =>
    (owners.has(pageOf(path)) ? OWNER : 1) *
    (options.path && pageOf(path) === pageOf(options.path) ? SAME_PAGE : 1);
  const scored = index.entries.map(({passage, counts, length}) => {
    let score = 0;
    for (const [word, weight] of weights) {
      const count = counts.get(word);
      if (!count) continue;
      const seen = index.seenIn.get(word) ?? 0;
      const rare = Math.log(1 + (index.entries.length - seen + 0.5) /
        (seen + 0.5));
      score += weight * rare * (count * (K1 + 1)) /
        (count + K1 * (1 - B + B * length / index.average));
    }
    return {passage, score: score * boost(passage.path)};
  }).filter(({score}) => score >= MIN_SCORE)
    .sort((a, b) => b.score - a.score);
  const found: AskOutmorePassage[] = [];
  let bytes = 0;
  for (const {passage} of scored) {
    // Several pages repeat the same line; one copy is enough.
    if (found.some((other) => other.text === passage.text)) continue;
    bytes += Buffer.byteLength(passage.text) + passage.heading.length + 80;
    if (bytes > MAX_BYTES || found.length === MAX_PASSAGES) break;
    found.push(passage);
  }
  return found;
}
