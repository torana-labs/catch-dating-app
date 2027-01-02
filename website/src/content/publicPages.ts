import {brand} from "./brand.ts";

/** Words the event page and the organizer page share. */
export const publicPageReviewCopy = {
  verified: `Booked on ${brand.name}`,
  unverified: "Unverified",
  rated: (stars: number) => `${stars} out of 5`,
  /** Under the reviews when one of them is marked Unverified. */
  unverifiedNote: `Reviews marked Unverified are from people who didn’t book on ${brand.name}.`,
  reply: (host: string, message: string) => `${host} replied: ${message}`,
} as const;
