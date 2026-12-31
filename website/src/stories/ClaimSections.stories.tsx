import type {Meta, StoryObj} from "@storybook/react-vite";
import {brand} from "@catch/brand";
import {CatchPageBody, CatchRoot} from "@catch/web-ui";
import type {ReactNode} from "react";
import {
  ClaimHeroSection,
  ClaimSearchSection,
  ClaimUrlStateSection,
} from "../features/claims/ui/sections/ClaimPageSections";
import type {ClaimFlowController} from "../features/claims/controllers/useClaimFlowController";
import {InstantClaimPanel} from "../features/claims/ui/sections/InstantClaimSection";
import type {InstantClaimController} from "../features/claims/controllers/useInstantClaimController";
import {directoryOrganizerOf} from "./fixtures/directoryOrganizers";
import {hostListings} from "./fixtures/hostListings";
import {organizerPolicyForListing} from "../features/organizers/model/organizerPolicy";
import type {DirectoryOrganizer, HostListing} from "../features/organizers/model/types";

const claimableListing = directoryOrganizerOf(hostListings.find((listing) => organizerPolicyForListing(listing).claimState === "unclaimed") ?? requireListing("moonmoth"));
const claimedListing = directoryOrganizerOf(hostListings.find((listing) =>
  ["firstParty", "ownerVerified"].includes(organizerPolicyForListing(listing).trustState)) ?? requireListing("club-sales-sunday-table"), "owned");

/** The boards' frames: the phone boards at 390 and the desktop board at 1280. */
const viewports = {
  claimPhone: {name: "Claim · phone 390", styles: {width: "390px", height: "900px"}, type: "mobile"},
  claimDesktop: {name: "Claim · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
} as const;
const phone = {viewport: {value: "claimPhone", isRotated: false}};
const desktop = {viewport: {value: "claimDesktop", isRotated: false}};

/** A claim section on the white ground, inside the page body the route gives it. */
function Page({children}: {children: ReactNode}) {
  return <CatchRoot theme="day"><CatchPageBody gutter={false} pt="s4">{children}</CatchPageBody></CatchRoot>;
}

const meta = {
  title: "Marketing Website/Claims/Sections",
  decorators: [(Story) => <Page><Story /></Page>],
  parameters: {
    viewport: {options: viewports},
    catchComponentRegistry: {
      path: "design/website/components.json",
    },
    catchRouteContract: {
      path: "design/website/routes.json",
    },
  },
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

export const ClaimHero: Story = {
  name: "Hero · selected listing",
  parameters: {
    catchComponent: {
      id: "claim_hero_section",
      routeIds: ["claim", "claim_lookup"],
      states: ["no-listing", "selected-listing"],
    },
  },
  render: () => <ClaimHeroSection listing={claimableListing} />,
};

export const ClaimHeroNoListing: Story = {
  name: "Hero · no listing",
  parameters: {
    catchComponent: {
      id: "claim_hero_section",
      routeIds: ["claim", "claim_lookup"],
      states: ["no-listing"],
    },
  },
  render: () => <ClaimHeroSection listing={null} />,
};

export const ClaimUrlState: Story = {
  name: "URL state · already claimed",
  parameters: {
    catchComponent: {
      id: "claim_url_state_section",
      routeIds: ["claim", "claim_lookup"],
      states: ["already-claimed"],
    },
  },
  render: () => (
    <ClaimUrlStateSection
      state="alreadyClaimed"
      listing={claimedListing}
      lookup={claimedListing.slug}
      requestId={null}
    />
  ),
};

export const ClaimUrlStatePending: Story = {
  name: "URL state · pending claim",
  parameters: {
    catchComponent: {
      id: "claim_url_state_section",
      routeIds: ["claim", "claim_lookup"],
      states: ["pending-claim"],
    },
  },
  render: () => (
    <ClaimUrlStateSection
      state="pendingClaim"
      listing={claimableListing}
      lookup={claimableListing.slug}
      requestId="claim_req_123"
    />
  ),
};

export const ClaimUrlStateNotFound: Story = {
  name: "URL state · not found",
  parameters: {
    catchComponent: {
      id: "claim_url_state_section",
      routeIds: ["claim", "claim_lookup"],
      states: ["not-found"],
    },
  },
  render: () => (
    <ClaimUrlStateSection
      state="notFound"
      listing={null}
      lookup="missing-organizer"
      requestId={null}
    />
  ),
};

export const ClaimSearch: Story = {
  name: "Search · listing search",
  parameters: {
    catchComponent: {
      id: "claim_search_section",
      routeIds: ["claim", "claim_lookup"],
      states: ["listing-search"],
    },
  },
  render: () => <ClaimSearchSection controller={mockClaimController({listing: null, query: "dinner"})} />,
};

export const ClaimSearchSelected: Story = {
  name: "Search · selected listing",
  parameters: {
    catchComponent: {
      id: "claim_search_section",
      routeIds: ["claim", "claim_lookup"],
      states: ["selected-listing"],
    },
  },
  render: () => <ClaimSearchSection controller={mockClaimController()} />,
};

const inHalfAnHour = "2026-10-31T12:30:00.000Z";
const instagramAttempt = {attemptId: "attempt-1", organizerId: claimableListing.organizerId, method: "instagramMessage" as const,
  code: "482173", proofText: "482173", proofTarget: "driftwoodbayrunners", catchInstagramHandle: brand.social.instagramHandle,
  expiresAt: inHalfAnHour};
const lumaAttempt = {...instagramAttempt, method: "lumaDescription" as const, proofText: "catch-482173",
  proofTarget: "https://lu.ma/driftwoodbayrunners", catchInstagramHandle: null};

export const InstantClaimChoose: Story = {
  name: "Instant check · choose (RbWebClaimChoose)",
  globals: phone,
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["choose"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({})} listing={claimableListing} />,
};

export const InstantClaimInstagram: Story = {
  name: "Instant check · Instagram code (RbWebClaimCode)",
  globals: phone,
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["instagram-code"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "code", attempt: instagramAttempt})} listing={claimableListing} />,
};

export const InstantClaimWrongSender: Story = {
  name: "Instant check · wrong sender",
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["instagram-wrong-sender"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "code", attempt: instagramAttempt, rejection: "wrongSender"})} listing={claimableListing} />,
};

export const InstantClaimLuma: Story = {
  name: "Instant check · Luma code",
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["luma-code"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "code", attempt: lumaAttempt})} listing={claimableListing} />,
};

export const InstantClaimExpired: Story = {
  name: "Instant check · expired",
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["expired"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "code", attempt: instagramAttempt, expired: true})} listing={claimableListing} />,
};

export const InstantClaimDone: Story = {
  name: "Instant check · verified (RbWebClaimDone)",
  globals: phone,
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["verified"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "done"})} listing={claimableListing} />,
};

export const InstantClaimReview: Story = {
  name: "Instant check · review request (RbWebClaimReview)",
  globals: phone,
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["review"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "review",
    proofLinks: "https://driftwoodbayrunners.example"})} listing={claimableListing} />,
};

export const InstantClaimNoMethods: Story = {
  name: "Instant check · no code check, review only",
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["review-only"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "review", methods: [], chosen: undefined})}
    listing={claimableListing} />,
};

export const InstantClaimRequested: Story = {
  name: "Instant check · review requested (RbWebClaimSent)",
  globals: phone,
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["requested"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "requested"})} listing={claimableListing} />,
};

export const InstantClaimPendingReview: Story = {
  name: "Instant check · after a review request",
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["pending-review"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({})} listing={claimableListing} pendingReview />,
};

export const InstantClaimSignIn: Story = {
  name: "Instant check · sign in (RbWebClaimSignIn)",
  globals: phone,
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["account"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "account", account: mockAccount({ready: false, account: null})})}
    listing={claimableListing} />,
};

export const InstantClaimLoading: Story = {
  name: "Instant check · checking the ways in",
  globals: phone,
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["loading"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "loading"})} listing={claimableListing} />,
};

export const InstantClaimDesktop: Story = {
  name: "Instant check · Instagram code, desktop (RbWebClaimDesktop)",
  globals: desktop,
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["instagram-code"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({phase: "code", attempt: instagramAttempt})} listing={claimableListing} />,
};

export const InstantClaimChooseDesktop: Story = {
  name: "Instant check · choose, desktop",
  globals: desktop,
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["choose"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({})} listing={claimableListing} />,
};

export const InstantClaimError: Story = {
  name: "Instant check · a check failed",
  globals: phone,
  parameters: {
    catchComponent: {
      id: "claim_instant_check_panel",
      routeIds: ["claim", "claim_lookup"],
      states: ["error"],
    },
  },
  render: () => <InstantClaimPanel controller={mockInstantController({error: "That didn’t work. Try again in a moment."})} listing={claimableListing} />,
};

function mockAccount(overrides: Record<string, unknown> = {}): InstantClaimController["account"] {
  const noop = () => undefined;
  return {
    id: "claim-account", uid: "owner-1", account: {displayName: "Rhea Kapoor", phoneNumber: "+919000000015"}, ready: true,
    loading: false, pending: false, status: {message: "", tone: "is-idle"}, displayName: "Rhea Kapoor", setDisplayName: noop,
    phoneNumber: "+91 90000 00015", setPhoneNumber: noop, dateOfBirth: "", setDateOfBirth: noop, code: "", setCode: noop,
    stage: "phone", recaptchaId: "claim-recaptcha", verified: false, ageRequired: false, ageIneligible: false,
    handleSubmit: noop, restartVerification: noop, resendIn: 28, resendCode: noop, refresh: noop,
    ...overrides,
  } as unknown as InstantClaimController["account"];
}

function mockInstantController(overrides: Partial<InstantClaimController>): InstantClaimController {
  const methods = [
    {method: "instagramMessage" as const, available: true, proofTarget: "driftwoodbayrunners", unavailableReason: null},
    {method: "lumaDescription" as const, available: true, proofTarget: "https://lu.ma/driftwoodbayrunners",
      unavailableReason: null},
  ];
  const noop = () => undefined;
  return {
    account: mockAccount(),
    phase: "choose", methods, chosen: methods[0], attempt: null, expired: false, copied: false, error: "",
    rejection: null, lumaMissing: false, starting: false, checking: false, catchInstagramHandle: brand.social.instagramHandle,
    proofLinks: "", setProofLinks: noop, note: "", setNote: noop, requesting: false,
    setMethod: noop, showCode: async () => undefined, checkLuma: async () => undefined, copyCode: noop, chooseAgain: noop,
    openReview: noop, requestReview: async () => undefined,
    ...overrides,
  };
}

function mockClaimController(overrides: Partial<ClaimFlowController> = {}): ClaimFlowController {
  const listing = claimableListing;
  return {
    activeRequestId: null,
    claimLookup: null,
    claimUrlState: null,
    clearListing: () => undefined,
    listing,
    listingFromLink: false,
    markClaimStarted: () => undefined,
    query: listing.name,
    searchResults: [listing],
    selectListing: (_listing: DirectoryOrganizer) => undefined,
    setQuery: (_query: string) => undefined,
    ...overrides,
  };
}

function requireListing(id: string): HostListing {
  const listing = hostListings.find((item) => item.id === id);
  if (!listing) {
    throw new Error(`Missing generated organizer listing fixture: ${id}`);
  }
  return listing;
}
