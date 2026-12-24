import {FieldValue} from "firebase-admin/firestore";

// Counts what one connected agent uses against its limits, for every agent
// door (README.md, Limits). Agents send many calls at once, so the count is
// added blindly and then read back: a transaction that reads first makes calls
// that arrive together cancel each other. Reading back after adding keeps the
// limit exact, because the last call let in has seen every other one let in.

export interface Counter {
  ref: FirebaseFirestore.DocumentReference;
  amount: number;
  limit: number;
  /** The rest of the counter's record. */
  record: Record<string, unknown>;
}

/**
 * Adds to every counter and answers with the new counts, or adds nothing and
 * answers null when that would pass one of the limits.
 */
export async function spend(counters: Counter[]): Promise<number[] | null> {
  const counts = () => Promise.all(counters.map(async ({ref}) =>
    Number((await ref.get()).data()?.count ?? 0)));
  const add = (sign: 1 | -1) => Promise.all(counters.map(
    ({ref, amount, record}) => ref.set({...record,
      count: FieldValue.increment(sign * amount)}, {merge: true})));

  const before = await counts();
  if (before.some((count, index) =>
    count + counters[index].amount > counters[index].limit)) return null;
  await add(1);
  const after = await counts();
  if (after.every((count, index) => count <= counters[index].limit)) {
    return after;
  }
  await add(-1);
  return null;
}
