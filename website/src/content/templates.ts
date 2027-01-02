export const websiteTemplates = {
  listingHasOwner: (name: string) => `${name} already has owner context.`,
  listingClaimUnavailable: (name: string) => `You can’t claim ${name} yet`,
} as const;
