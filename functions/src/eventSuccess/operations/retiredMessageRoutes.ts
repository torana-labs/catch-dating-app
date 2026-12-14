/**
 * SMS and RCS event messages retired (#1060). Released Host builds still
 * name their routes: a practice plan defaults to WhatsApp then SMS, and an
 * older saved choice may name RCS. Input from those builds drops the retired
 * routes before validation, so the build keeps saving with the WhatsApp
 * route it also carries. A plan that named only retired routes is left with
 * none and fails validation, as any plan without a channel does.
 */
const retired = new Set(["catchEventSms", "catchEventRcs"]);

/** Removes retired route ids and route selections from any nested array. */
export function withoutRetiredMessageRoutes(value: unknown): unknown {
  if (Array.isArray(value)) {
    return value.filter((item) => !isRetiredRoute(item))
      .map(withoutRetiredMessageRoutes);
  }
  if (typeof value !== "object" || value === null) return value;
  return Object.fromEntries(Object.entries(value)
    .filter(([key]) => !retired.has(key))
    .map(([key, item]) => [key, withoutRetiredMessageRoutes(item)]));
}

function isRetiredRoute(item: unknown): boolean {
  if (typeof item === "string") return retired.has(item);
  return typeof item === "object" && item !== null && !Array.isArray(item) &&
    retired.has((item as {routeId?: unknown}).routeId as string);
}
