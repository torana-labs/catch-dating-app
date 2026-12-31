/**
 * One CSV field, quoted when it holds a separator, quote or newline, and
 * defused when a spreadsheet would read it as a formula.
 * @param {string} value Field text.
 * @return {string} CSV field.
 */
export function csvField(value: string): string {
  const safe = /^[=+\-@\t\r]/u.test(value) && !/^-?[0-9.]+$/u.test(value) ?
    `'${value}` : value;
  return /[",\n\r]/u.test(safe) ? `"${safe.replace(/"/gu, "\"\"")}"` : safe;
}
