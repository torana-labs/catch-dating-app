export type ProgramFunctionStatus =
  "scheduled" | "completed" | "cancelled";

export interface ProgramFunctionLike {
  functionId: string;
  name: string;
  // Epoch milliseconds in UTC.
  startsAt: number;
  // Epoch milliseconds in UTC.
  endsAt: number;
  venueName?: string | null;
  status: ProgramFunctionStatus;
  revision: number;
}

export interface ProgramDayGroup {
  // Sortable YYYY-MM-DD day in the program timezone.
  dayKey: string;
  label: string;
  functions: ProgramFunctionLike[];
}

export function requireMillis(value: number, label: string): void {
  if (!Number.isSafeInteger(value) || value < 0) {
    throw new RangeError(
      `${label} must be a non-negative safe integer of milliseconds.`);
  }
}

export function orderFunctions<T extends ProgramFunctionLike>(
  functions: ReadonlyArray<T>,
): T[] {
  // Array.prototype.sort is stable, so equal startsAt keeps input order.
  return [...functions].sort((a, b) => a.startsAt - b.startsAt);
}

export function groupFunctionsByDay(
  functions: ReadonlyArray<ProgramFunctionLike>,
  timeZone: string,
): ProgramDayGroup[] {
  const keyFormat = new Intl.DateTimeFormat("en-US", {
    timeZone, year: "numeric", month: "2-digit", day: "2-digit",
  });
  const labelFormat = new Intl.DateTimeFormat("en-US", {
    timeZone, weekday: "long", month: "long", day: "numeric",
    year: "numeric",
  });
  const groups = new Map<string, ProgramDayGroup>();
  for (const fn of orderFunctions(functions)) {
    const dayKey = dayKeyFor(keyFormat, fn.startsAt);
    let group = groups.get(dayKey);
    if (!group) {
      group = {
        dayKey,
        label: labelFormat.format(fn.startsAt),
        functions: [],
      };
      groups.set(dayKey, group);
    }
    group.functions.push(fn);
  }
  return [...groups.values()].sort((a, b) =>
    a.dayKey < b.dayKey ? -1 : a.dayKey > b.dayKey ? 1 : 0);
}

function dayKeyFor(format: Intl.DateTimeFormat, millis: number): string {
  let year = "";
  let month = "";
  let day = "";
  for (const part of format.formatToParts(millis)) {
    if (part.type === "year") year = part.value;
    if (part.type === "month") month = part.value;
    if (part.type === "day") day = part.value;
  }
  return `${year}-${month}-${day}`;
}
