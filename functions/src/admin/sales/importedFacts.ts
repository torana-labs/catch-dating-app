import {normalizeInstagram, normalizeWebsite} from "./contactEndpoints";

// What an import already told us about a host. The import keeps each row as it
// came, and a host is made without its summary, so this reads the kept row.

export interface PublicFacts {
  name: string | null;
  city: string | null;
  instagramHandle: string | null;
  website: string | null;
}

export interface ImportedFacts {
  summary: string | null;
  score: Record<string, string | number | boolean | null> | null;
  /** From the row, not checked: it goes on the host with a review. */
  instagramHandle: string | null;
  website: string | null;
  importedAt: string;
}

type Cell = {column?: unknown; value?: unknown};
const ROWS_READ = 5;
const EMAIL = /[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/iu;
const PHONE = /(?<![\w])(?:\+|00)?\d[\d\s().-]{6,18}\d(?![\w])/gu;

const HOST_WORD = "(?:host|brand|club|community|group|organi[sz]er|account)";
/** "Name", "Club name" or "Organizer", never "Contact name". */
const NAME_COLUMN = new RegExp(`^(?:${HOST_WORD}|(?:${HOST_WORD}\\s+)?name)$`,
  "iu");

/** Whether text holds an email address or a phone number. */
export function holdsPrivateAddress(value: string): boolean {
  return EMAIL.test(value) || (value.match(PHONE) ?? []).some((part) =>
    // Dates and years look like short phone numbers.
    !/^\d{4}-\d\d?-\d\d?/u.test(part) && part.replace(/\D/gu, "").length >= 9);
}

/** A row's own text, or null when it holds someone's private address. */
export function publicText(value: unknown): string | null {
  return typeof value === "string" && value.trim() &&
    !holdsPrivateAddress(value) ? value.trim() : null;
}

/**
 * The public details in a row's cells, found by column name. Every other cell
 * stays unread: it may hold a person's address.
 */
export function publicFactsFromCells(cells: readonly Cell[] | null |
  undefined): PublicFacts {
  const filled = (cells ?? []).flatMap(({column, value}) =>
    typeof column === "string" && typeof value === "string" && value.trim() ?
      [{column: column.trim(), value: value.trim()}] : []);
  const first = <T>(columns: RegExp, read: (value: string) => T | null) => {
    for (const cell of filled) {
      const found = columns.test(cell.column) ? read(cell.value) : null;
      if (found) return found;
    }
    return null;
  };
  return {
    name: first(NAME_COLUMN, publicText),
    city: first(/^(?:city|town|location|base(?:d in)?)$/iu, publicText),
    instagramHandle: first(/\b(?:instagram|insta|ig)\b/iu,
      normalizeInstagram),
    website: first(/\b(?:website|site|web|url|link)\b/iu, (value) =>
      normalizeInstagram(value) && /instagram/iu.test(value) ? null :
        normalizeWebsite(value)),
  };
}

/**
 * What the latest import said about a host, or null if none did. An assistant
 * never gets a summary that holds an address.
 */
export async function importedFacts(db: FirebaseFirestore.Firestore,
  organizerId: string, delegated: boolean): Promise<ImportedFacts | null> {
  const found = await db.collection("salesImportRows")
    .where("organizerId", "==", organizerId).limit(ROWS_READ).get();
  const rows = found.docs.map((doc) => doc.data()).sort((left, right) =>
    String(right.importedAt).localeCompare(String(left.importedAt)));
  if (!rows.length) return null;
  const facts = rows.map((row) => publicFactsFromCells(row.originalCells));
  const summaries = rows.map((row) => delegated ?
    publicText(row.originalSummary) : (row.originalSummary ?? null));
  return {
    summary: summaries.find((summary) => summary) ?? null,
    score: rows.find((row) => row.originalScore)?.originalScore ?? null,
    instagramHandle: facts.find((row) => row.instagramHandle)
      ?.instagramHandle ?? null,
    website: facts.find((row) => row.website)?.website ?? null,
    importedAt: String(rows[0].importedAt),
  };
}
