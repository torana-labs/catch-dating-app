/**
 * One guest as a host without "contacts" gets them: no phone number or email.
 * A guest saved without a name goes by one of those, so that name goes too.
 */
export function withoutContactDetails<T extends {
  displayName?: string | null;
  phoneE164: string | null;
  email: string | null;
}>(row: T): T {
  const unnamed = !!row.displayName && (row.displayName === row.phoneE164 ||
    row.displayName === row.email);
  return {...row, ...(unnamed ? {displayName: "Guest"} : {}),
    phoneE164: null, email: null};
}

/** Whether a form question's answer is a contact detail. */
export function asksForContactDetails(question: {
  kind: string; privacyClass: string;
}): boolean {
  return question.kind === "phone" || question.kind === "email" ||
    question.privacyClass === "contact";
}
