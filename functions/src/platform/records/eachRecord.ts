import * as logger from "firebase-functions/logger";
import {errorFacts} from "../callables/hiddenCause";

/**
 * Does [work] for each record in turn. A record that fails is logged and left
 * for the next run: a timer finds the same records every time, so stopping at
 * one would keep every record after it waiting for good.
 * @param {string} what What is being done, in plain words.
 * @param {readonly T[]} records The records that are due.
 * @param {(record: T) => Promise<unknown>} work The work for one of them.
 * @return {Promise<number>} How many failed.
 */
export async function eachRecord<T extends {id: string}>(what: string,
  records: readonly T[], work: (record: T) => Promise<unknown>):
  Promise<number> {
  let failed = 0;
  for (const record of records) {
    try {
      await work(record);
    } catch (error) {
      failed++;
      logger.error(`${what}: one record failed and the rest went on.`,
        {id: record.id, error: errorFacts(error)});
    }
  }
  return failed;
}
