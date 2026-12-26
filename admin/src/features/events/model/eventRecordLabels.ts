import {brand} from "@catch/brand";
import {formatMinorAmount} from "../../../shared/config/money";
import type {AdminEventDetails} from "../../../shared/types/adminTypes";
import type {EventDirectoryRow} from "../api/eventDirectoryRepository";

export type RecordTone = "success" | "warning" | "danger" | "info" |
  "neutral";

export interface ToneText {
  text: string;
  tone: RecordTone | null;
}

const platformLabels: Record<NonNullable<EventDirectoryRow["platform"]>,
  string> = {
  bookMyShow: "BookMyShow",
  district: "District",
  luma: "Luma",
  partiful: "Partiful",
  sortMyScene: "SortMyScene",
};

/** "Catch" for events made in Catch, else the platform it came from. */
export function eventSourceLabel(
  row: Pick<EventDirectoryRow, "source" | "platform">
): {label: string; tone: "brand" | "neutral"} {
  if (row.source === "catch") return {label: brand.name, tone: "brand"};
  return {
    label: row.platform ? platformLabels[row.platform] : "Imported",
    tone: "neutral",
  };
}

/** "Made in Catch" or "From Luma", for an event's facts. */
export function eventOriginLabel(
  row: Pick<EventDirectoryRow, "source" | "platform">
): string {
  return row.source === "catch" ? `Made in ${brand.name}` :
    `From ${eventSourceLabel(row).label}`;
}

export function eventStatusLabel(
  status: EventDirectoryRow["status"]
): ToneText {
  switch (status) {
  case "live": return {text: "Live", tone: "success"};
  case "full": return {text: "Full", tone: "neutral"};
  case "draft": return {text: "Draft", tone: null};
  case "needsCheck": return {text: "Needs a check", tone: "warning"};
  case "cancelled": return {text: "Cancelled", tone: "danger"};
  case "removed": return {text: "Taken down", tone: null};
  }
}

/** "26 of 32" for a Catch event; imported events don't report bookings. */
export function eventBookedLabel(
  row: Pick<EventDirectoryRow, "bookedCount" | "capacityLimit">
): string {
  if (row.bookedCount === null) return "—";
  return row.capacityLimit ? `${row.bookedCount} of ${row.capacityLimit}` :
    String(row.bookedCount);
}

/** "₹499" for a paid ticket in the event's own currency, "Free" otherwise. */
export function eventPriceLabel(
  event: Pick<AdminEventDetails, "priceInPaise" | "currency">
): string {
  return event.priceInPaise > 0 ?
    formatMinorAmount(event.priceInPaise, event.currency) : "Free";
}
