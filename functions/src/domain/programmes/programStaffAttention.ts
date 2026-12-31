
// Staff attention sends as the programme live board and its read model see
// them: the organizerMomentSends journal rows written for staffAttention
// actions, and the duties a caller's grant lets them read.

export interface StaffAttentionSend {
  runId: string;
  momentId: string;
  scopeKind: string;
  scopeId: string;
  duty: string;
  severity: "info" | "warning" | "urgent";
  title: string;
  createdAtMillis: number;
}

/** Lenient journal parse matching organizerAttention: sends written before
 *  the projection fields shipped drop out rather than failing the read. */
export function staffAttentionSend(
  snapshot: FirebaseFirestore.DocumentSnapshot
): StaffAttentionSend | null {
  const data = snapshot.data() as Record<string, unknown> | undefined;
  if (!data) return null;
  const {runId, momentId, scopeKind, scopeId, duty, severity, title} = data;
  const createdAtMillis = data.createdAtMillis;
  if (typeof runId !== "string" || typeof momentId !== "string" ||
      (scopeKind !== "event" && scopeKind !== "program") ||
      typeof scopeId !== "string" || typeof duty !== "string" ||
      (severity !== "info" && severity !== "warning" &&
        severity !== "urgent") ||
      typeof title !== "string" || typeof createdAtMillis !== "number") {
    return null;
  }
  return {
    runId, momentId, scopeKind, scopeId, duty,
    severity: severity as StaffAttentionSend["severity"],
    title, createdAtMillis,
  };
}
