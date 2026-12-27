export const websiteTemplates = {
  listingHasOwner: (name: string) => `${name} already has owner context.`,
  listingClaimUnavailable: (name: string) => `${name} is not accepting owner requests yet.`,
} as const;
