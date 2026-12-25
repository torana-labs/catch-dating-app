import {brand} from "./brand.ts";

export const websiteTemplates = {
  listingHasOwner: (name: string) => `${name} already has owner context.`,
  listingClaimUnavailable: (name: string) => `${name} is not accepting owner requests yet.`,
  ratingLabel: (value: number) => `${value.toFixed(1)} rating`,
} as const;
