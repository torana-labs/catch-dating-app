import {brand} from "./brand.ts";

/** Words the event page and the organizer page share. */
export const publicPageReviewCopy = {
  verified: `Booked on ${brand.name}`,
  unverified: "Unverified",
  rated: "Rated",
  reply: (host: string, message: string) => `${host} replied: ${message}`,
} as const;
