import {randomBytes} from "node:crypto";

/**
 * A new id nobody can guess. It starts with a letter or digit: many contracts,
 * and both apps, refuse an id that starts with "-" or "_", which plain
 * base64url text does about once in 32.
 */
export function randomId(bytes: number): string {
  for (;;) {
    const id = randomBytes(bytes).toString("base64url");
    if (/^[A-Za-z0-9]/u.test(id)) return id;
  }
}
