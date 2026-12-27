export type ConversationPushRole = "consumer" | "host";

/** Selects unique app-specific addresses from installation rows. */
export function conversationPushTokens(
  installations: ReadonlyArray<Record<string, unknown>>,
  role: ConversationPushRole
): string[] {
  const tokens = installations.flatMap((installation) =>
    installation.appRole === role &&
      typeof installation.token === "string" &&
      installation.token.trim().length > 0 ? [installation.token] : []
  );
  return [...new Set(tokens)];
}
