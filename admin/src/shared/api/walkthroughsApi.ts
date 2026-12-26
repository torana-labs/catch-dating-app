import {brand} from "@catch/brand";
import {httpsCallable} from "./httpsCallable";
import type {AdminListWalkthroughBookingsCallablePayload} from
  "../../generated/contracts/adminListWalkthroughBookingsCallablePayload";
import type {AdminListWalkthroughBookingsCallableResponse} from
  "../../generated/contracts/adminListWalkthroughBookingsCallableResponse";
import type {AdminSetWalkthroughAvailabilityCallablePayload} from
  "../../generated/contracts/adminSetWalkthroughAvailabilityCallablePayload";
import type {AdminSetWalkthroughAvailabilityCallableResponse} from
  "../../generated/contracts/adminSetWalkthroughAvailabilityCallableResponse";
import type {AdminUpdateWalkthroughBookingCallablePayload} from
  "../../generated/contracts/adminUpdateWalkthroughBookingCallablePayload";
import type {AdminUpdateWalkthroughBookingCallableResponse} from
  "../../generated/contracts/adminUpdateWalkthroughBookingCallableResponse";
import {loadAdminCallableValidators} from "../../generated/validators/adminCallableValidators";
import {dataMode} from "./dataMode";
import {functions} from "./firebaseFunctions";

export type WalkthroughList = AdminListWalkthroughBookingsCallableResponse;
export type WalkthroughBooking = WalkthroughList["bookings"][number];
export type WalkthroughHours = WalkthroughList["calendar"]["settings"];
export type WalkthroughUpdate = AdminUpdateWalkthroughBookingCallablePayload;

async function call<Request extends object, Response>(name: string, payload: Request): Promise<Response> {
  const {validateAdminCallableRequest, validateAdminCallableResponse} = await loadAdminCallableValidators(name);
  validateAdminCallableRequest(name, payload);
  const result = await httpsCallable<Request, Response>(functions, name)(payload);
  validateAdminCallableResponse(name, result.data);
  return result.data;
}

const day = 86_400_000;
const indiaOffset = 5.5 * 3_600_000;
const indiaDay = (at: number) => new Date(at + indiaOffset).toISOString().slice(0, 10);

function sampleSlot(now: number, days: number, hour: number): WalkthroughBooking["slot"] {
  const startAt = new Date(`${indiaDay(now + days * day)}T${String(hour).padStart(2, "0")}:00:00.000+05:30`);
  const label = new Intl.DateTimeFormat("en-GB", {weekday: "short", day: "numeric", month: "short", timeZone: "Asia/Kolkata"})
    .format(startAt).replace(",", "");
  return {startAt: startAt.toISOString(), endAt: new Date(startAt.getTime() + 1_800_000).toISOString(),
    label: `${label}, ${String(hour).padStart(2, "0")}:00 IST`};
}

/** Fictional bookings: one to confirm, one confirmed, one cancelled and one already held. */
export function sampleWalkthroughs(now: number): WalkthroughBooking[] {
  const booking = (letter: string, slot: WalkthroughBooking["slot"], patch: Partial<WalkthroughBooking>): WalkthroughBooking => {
    const bookingId = `wt-${letter.repeat(40)}`;
    return {bookingId, status: "booked", slot, phone: "+919800000001", name: "Kavya Rao", details: {}, cityId: "mumbai", confirmed: false,
      staffConfirmation: null, cancellation: null, rescheduleCount: 0, createdAt: new Date(Math.min(now, Date.parse(slot.startAt)) - 2 * day).toISOString(),
      updatedAt: new Date(Math.min(now, Date.parse(slot.startAt)) - 2 * day).toISOString(), managePath: `/start/walkthrough/manage?booking=${bookingId}`,
      inboxItemId: `walkthrough-${bookingId}`, ...patch};
  };
  const confirmation = (slot: WalkthroughBooking["slot"], ago: number): Partial<WalkthroughBooking> => ({confirmed: true,
    staffConfirmation: {byUid: "sample-owner", at: new Date(now - ago * day).toISOString(), slotStartAt: slot.startAt, note: "Sent the details"}});
  const tomorrow = sampleSlot(now, 1, 11);
  const later = sampleSlot(now, 3, 16);
  const past = sampleSlot(now, -4, 15);
  return [
    booking("a", tomorrow, {details: {organisation: "Quayside Supper Club", whatYouRun: "Supper clubs for 14, twice a month"}, rescheduleCount: 1}),
    booking("b", later, {name: "Arjun Bhatia", phone: "+919800000002", cityId: "pune", details: {organisation: "Hillfort Run Club"},
      ...confirmation(later, 0.5)}),
    booking("c", sampleSlot(now, -6, 12), {name: "Meher Shah", phone: "+919800000003", status: "cancelled",
      cancellation: {at: new Date(now - 7 * day).toISOString(), by: "booker_phone", reason: null}}),
    booking("d", past, {name: "Dev Nair", phone: "+919800000004", details: {organisation: "Tiny Orbit"}, ...confirmation(past, 5)}),
  ];
}

export const sampleWalkthroughHours: WalkthroughHours = {enabled: true, slotMinutes: 30, leadTimeMinutes: 120, horizonDays: 14,
  weeklyWindows: [1, 2, 3, 4, 5].map((weekday) => ({weekday, start: "10:00", end: "18:00"})), closedDates: []};

let sampleBookings: WalkthroughBooking[] | null = null;
let sampleHours: WalkthroughList["availability"] = null;
const samples = () => (sampleBookings ??= sampleWalkthroughs(Date.now()));

/** The bookings whose slots fall in a range of days, India time, with the hours the website offers. */
export async function listWalkthroughs(input: {fromDate: string; days: number}): Promise<WalkthroughList> {
  if (dataMode() !== "sample") {
    return call<AdminListWalkthroughBookingsCallablePayload, WalkthroughList>("adminListWalkthroughBookings", {...input, includeCancelled: true});
  }
  const toDate = indiaDay(Date.parse(`${input.fromDate}T00:00:00.000+05:30`) + (input.days - 1) * day);
  return {generatedAt: new Date().toISOString(), timeZone: "Asia/Kolkata", fromDate: input.fromDate, toDate, availability: sampleHours,
    calendar: {source: sampleHours ? "saved" : "default", settings: sampleHours?.settings ?? sampleWalkthroughHours}, openSlotCount: 148,
    bookings: samples().filter(({slot}) => indiaDay(Date.parse(slot.startAt)) >= input.fromDate && indiaDay(Date.parse(slot.startAt)) <= toDate)
      .sort((left, right) => left.slot.startAt.localeCompare(right.slot.startAt)), truncated: false};
}

/** Records that staff confirmed the time on WhatsApp, or cancels the booking and frees its time. */
export async function updateWalkthrough(input: WalkthroughUpdate): Promise<WalkthroughBooking> {
  if (dataMode() !== "sample") {
    return (await call<WalkthroughUpdate, AdminUpdateWalkthroughBookingCallableResponse>("adminUpdateWalkthroughBooking", input)).booking;
  }
  const before = samples().find((row) => row.bookingId === input.bookingId);
  if (!before) throw new Error("We could not find that booking.");
  const at = new Date().toISOString();
  const after: WalkthroughBooking = input.action === "confirm" ?
    {...before, confirmed: true, updatedAt: at,
      staffConfirmation: {byUid: "sample-owner", at, slotStartAt: before.slot.startAt, note: input.note ?? null}} :
    {...before, status: "cancelled", confirmed: false, updatedAt: at, cancellation: {at, by: "staff", reason: input.note ?? null}};
  sampleBookings = samples().map((row) => row.bookingId === after.bookingId ? after : row);
  return after;
}

/** Saves the hours the website offers. The server refuses a save made from an older copy. */
export async function saveWalkthroughHours(input: AdminSetWalkthroughAvailabilityCallablePayload): Promise<void> {
  if (dataMode() !== "sample") {
    await call<AdminSetWalkthroughAvailabilityCallablePayload, AdminSetWalkthroughAvailabilityCallableResponse>(
      "adminSetWalkthroughAvailability", input);
    return;
  }
  sampleHours = {settings: input.settings, revision: input.expectedRevision + 1, updatedAt: new Date().toISOString(), updatedByUid: "sample-owner"};
}

/** What staff paste to the host on WhatsApp. The link opens the booking for whoever holds the number it was made with. */
export function walkthroughConfirmationText(booking: WalkthroughBooking, siteUrl: (path: `/${string}`) => string): string {
  const first = booking.name?.trim().split(/\s+/u)[0];
  return `Hi${first ? ` ${first}` : ""}, your ${brand.name} walkthrough is confirmed for ${booking.slot.label}. ` +
    `To change the time: ${siteUrl(booking.managePath as `/${string}`)}`;
}
