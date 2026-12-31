/**
 * The second number a guest keeps, as the part of the document to write.
 * There is none without a first number, and it is never the first one again.
 * A guest who never had one gets no field.
 * @param {string|null} phone The guest's first number after this write.
 * @param {string|null|undefined} supplied The second number sent; undefined
 *   keeps the one they have.
 * @param {object|undefined} existing The guest before this write.
 * @return {object} The field to spread into the document.
 */
export function programGuestBackupPhone(phone: string | null,
  supplied: string | null | undefined,
  existing: {backupPhoneE164?: string | null} | undefined):
  {backupPhoneE164?: string | null} {
  const wanted = supplied === undefined ?
    existing?.backupPhoneE164 ?? null : supplied;
  const kept = phone !== null && wanted !== phone ? wanted : null;
  return kept === null && existing?.backupPhoneE164 === undefined ? {} :
    {backupPhoneE164: kept};
}
