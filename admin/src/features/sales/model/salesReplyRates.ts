import {brand} from "@catch/brand";
import type {SalesCopySlot} from "../api/salesFunnelRepository";

/** Below this many sends a rate says more about luck than about the copy. */
export const MIN_SENDS_FOR_RATE = 5;

export const salesChannelLabels: Record<string, string> = {instagram_dm: "Instagram DM", whatsapp: "WhatsApp",
  email: "Email", other: "Other", unknown: "Not recorded"};
export const salesRecipientLabels: Record<string, string> = {organizer_account: "The organizer's own account",
  person: "A person at the organizer", unknown: "Not recorded"};
export const salesCopySlotLabels: Record<SalesCopySlot, string> = {observation: "Observation",
  capability: `What ${brand.name} does`, reference: "Reference", cta: "Ask"};

/** A reply rate as staff read it, or "Too few" below the minimum sends. */
export function replyRate(sends: number, replied: number): string {
  return sends >= MIN_SENDS_FOR_RATE ? `${Math.round((replied / sends) * 100)}%` : "Too few";
}
