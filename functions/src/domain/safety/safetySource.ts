import type {ReportDocument} from "../../platform/generated/firestoreAdminTypes";

type SafetySource = Exclude<ReportDocument["source"],
  "organizer" | "eventPhoto">;

const SOURCES: ReadonlySet<string> = new Set<SafetySource>(
  ["profile", "chat", "match", "support"]);

/**
 * Where a person was when they blocked or reported someone. A place this
 * version doesn't know counts as the profile: the block or report matters more
 * than where it came from.
 */
export function safetySource(value: unknown): SafetySource {
  const source = typeof value === "string" ? value.trim() : "";
  return SOURCES.has(source) ? source as SafetySource : "profile";
}
