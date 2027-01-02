export const websiteTemplates = {
  listingHasOwner: (name: string) => `${name} already has an owner.`,
  listingClaimUnavailable: (name: string) => `You can’t claim ${name} yet`,
} as const;
