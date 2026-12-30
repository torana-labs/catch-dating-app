import assert from "node:assert/strict";
import test from "node:test";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {
  createStripeHostOnboardingLinkHandler,
  refreshStripeHostPaymentAccountHandler,
  syncStripeConnectionByAccountId,
} from "./stripeHostAccounts";
import type {
  OrganizerPaymentConnectionDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {ConnectionOnboarding} from "./hostPaymentAccounts";
import {
  StripeAccountCreateInput,
  StripeAccountLinkInput,
  StripeAccountSnapshot,
  StripeClient,
} from "./stripe";
import {BRAND} from "../../platform/generated/brand";
import {copyRecord, seededRecords} from
  "../../platform/testing/storedRecord";

test("createStripeHostOnboardingLinkHandler stores the organizer's account",
  async () => {
    const firestore = new FakeFirestore(seededRecords({
      "users/host-2": {
        email: "manager@example.com",
        displayName: "Juniper Vale",
      },
      "organizers/club-1": organizerDoc(),
    }));
    const accountInputs: StripeAccountCreateInput[] = [];
    const linkInputs: StripeAccountLinkInput[] = [];

    const response = await createStripeHostOnboardingLinkHandler(
      buildRequest({
        data: {organizerId: " club-1 ", country: " us ",
          defaultCurrency: " usd "},
        auth: {uid: "host-2"},
      }),
      deps(firestore, {
        createConnectedAccount: async (input) => {
          accountInputs.push(input);
          return accountSnapshot();
        },
        createAccountLink: async (input) => {
          linkInputs.push(input);
          return {url: "https://connect.stripe.com/setup/c/acct_host"};
        },
      }, async (_db, uid, action) => {
        assert.equal(uid, "host-2");
        assert.equal(action, "createStripeHostOnboardingLink");
      })
    );

    assert.deepEqual(accountInputs, [{
      contactEmail: "manager@example.com",
      displayName: "Juniper Vale",
      country: "US",
      defaultCurrency: "USD",
    }]);
    assert.deepEqual(linkInputs, [{
      accountId: "acct_host",
      returnUrl: `${BRAND.web.origin}/you`,
      refreshUrl: `${BRAND.web.origin}/you`,
    }]);
    assert.deepEqual(response, {
      accountId: "acct_host",
      onboardingUrl: "https://connect.stripe.com/setup/c/acct_host",
    });
    assert.deepEqual(
      firestore.data["organizerPaymentConnections/club-1_stripe_test"],
      connectionDoc({
        connectedByUid: "host-2",
        revision: 1,
        createdAt: "server-now" as unknown as FirebaseFirestore.Timestamp,
        updatedAt: "server-now" as unknown as FirebaseFirestore.Timestamp,
        onboarding: onboarding({lastProviderEventId: null}),
      })
    );
    assert.equal(
      (firestore.data["organizerPaymentConnections/club-1_stripe_test"] as
        OrganizerPaymentConnectionDocument).connection,
      "hostedOnboarding"
    );
  });

test("createStripeHostOnboardingLinkHandler resumes the existing account",
  async () => {
    const firestore = new FakeFirestore(seededRecords({
      "users/host-1": {email: "owner@example.com", displayName: "Rowan Pike"},
      "organizers/club-1": organizerDoc(),
      "organizerPaymentConnections/club-1_stripe_test": connectionDoc(),
    }));

    await createStripeHostOnboardingLinkHandler(
      buildRequest({data: {organizerId: "club-1"}, auth: {uid: "host-1"}}),
      deps(firestore, {
        retrieveConnectedAccount: async (accountId) => {
          assert.equal(accountId, "acct_host");
          return accountSnapshot();
        },
        createAccountLink: async () => ({url: "https://connect.stripe.com/x"}),
      })
    );

    const stored = firestore.data[
      "organizerPaymentConnections/club-1_stripe_test"] as
      OrganizerPaymentConnectionDocument;
    assert.equal(stored.revision, 3);
    assert.equal(stored.createdAt, "created-at");
    assert.equal(stored.connectedByUid, "host-1");
    assert.equal(stored.onboarding?.lastProviderEventId, "evt_old");
  });

test("createStripeHostOnboardingLinkHandler refuses a non-manager",
  async () => {
    const firestore = new FakeFirestore(seededRecords({
      "users/guest-1": {email: "guest@example.com", displayName: "Ash Lowe"},
      "organizers/club-1": organizerDoc(),
    }));

    await assert.rejects(
      createStripeHostOnboardingLinkHandler(
        buildRequest({data: {organizerId: "club-1"}, auth: {uid: "guest-1"}}),
        deps(firestore, {})
      ),
      isHttpsError(
        "permission-denied",
        "Only organizer owners and managers can access this organizer."
      )
    );
    assert.equal(
      firestore.data["organizerPaymentConnections/club-1_stripe_test"],
      undefined
    );
  });

test("createStripeHostOnboardingLinkHandler requires an organizer",
  async () => {
    const firestore = new FakeFirestore(seededRecords({
      "users/host-1": {email: "owner@example.com", displayName: "Rowan Pike"},
    }));

    await assert.rejects(
      createStripeHostOnboardingLinkHandler(
        buildRequest({data: {}, auth: {uid: "host-1"}}),
        deps(firestore, {})
      ),
      (error: unknown) => error instanceof HttpsError &&
        error.code === "invalid-argument"
    );
  });

test("refreshStripeHostPaymentAccountHandler refreshes the connection",
  async () => {
    const firestore = new FakeFirestore(seededRecords({
      "organizers/club-1": organizerDoc(),
      "organizerPaymentConnections/club-1_stripe_test": connectionDoc(),
    }));

    const response = await refreshStripeHostPaymentAccountHandler(
      buildRequest({
        data: {organizerId: "club-1"},
        auth: {uid: "host-2"},
      }),
      deps(firestore, {
        retrieveConnectedAccount: async (accountId) => {
          assert.equal(accountId, "acct_host");
          return accountSnapshot({
            chargesEnabled: true,
            payoutsEnabled: true,
            detailsSubmitted: true,
            requirements: {
              currentlyDue: [],
              pastDue: [],
              pendingVerification: [],
              disabledReason: null,
            },
          });
        },
      }, async (_db, uid, action) => {
        assert.equal(uid, "host-2");
        assert.equal(action, "refreshStripeHostPaymentAccount");
      })
    );

    const expected = connectionDoc({
      status: "ready",
      revision: 3,
      updatedAt: "server-now" as unknown as FirebaseFirestore.Timestamp,
      onboarding: onboarding({
        chargesEnabled: true,
        payoutsEnabled: true,
        detailsSubmitted: true,
        status: "complete",
        requirementsCurrentlyDue: [],
      }),
    });
    assert.deepEqual(response.connection, expected);
    assert.deepEqual(
      firestore.data["organizerPaymentConnections/club-1_stripe_test"],
      expected
    );
  });

test("refreshStripeHostPaymentAccountHandler returns null with no account",
  async () => {
    const firestore = new FakeFirestore(seededRecords({
      "organizers/club-1": organizerDoc(),
    }));
    const response = await refreshStripeHostPaymentAccountHandler(
      buildRequest({data: {organizerId: "club-1"}, auth: {uid: "host-1"}}),
      deps(firestore, {})
    );
    assert.deepEqual(response, {connection: null});
  });

test("syncStripeConnectionByAccountId applies a webhook to the connection",
  async () => {
    const firestore = new FakeFirestore(seededRecords({
      "organizerPaymentConnections/club-1_stripe_test": connectionDoc(),
      "organizerPaymentConnections/rpc_other": {
        provider: "razorpay", connection: "oauth", accountId: "acct_host",
      },
    }));
    const other = copyRecord(
      firestore.data["organizerPaymentConnections/rpc_other"]);
    await syncStripeConnectionByAccountId({
      db: firestore as unknown as FirebaseFirestore.Firestore,
      stripeAccountId: "acct_host",
      account: accountSnapshot({
        requirements: {currentlyDue: [], pastDue: ["external_account"],
          pendingVerification: [], disabledReason: "requirements.past_due"},
      }),
      serverTimestamp: "server-now",
      lastProviderEventId: "evt_new",
    });
    const stored = firestore.data[
      "organizerPaymentConnections/club-1_stripe_test"] as
      OrganizerPaymentConnectionDocument;
    assert.equal(stored.status, "needsAttention");
    assert.equal(stored.onboarding?.status, "restricted");
    assert.equal(stored.onboarding?.lastProviderEventId, "evt_new");
    assert.equal(stored.connectedByUid, "host-1");
    assert.deepEqual(firestore.data["organizerPaymentConnections/rpc_other"],
      other);
  });

function deps(
  firestore: FakeFirestore,
  stripe: Partial<StripeClient>,
  checkRateLimit: NonNullable<
    Parameters<typeof createStripeHostOnboardingLinkHandler>[1]
  >["checkRateLimit"] = async () => undefined
): NonNullable<Parameters<typeof createStripeHostOnboardingLinkHandler>[1]> {
  return {
    firestore: () => firestore as unknown as FirebaseFirestore.Firestore,
    stripe: () => stripeClient(stripe),
    serverTimestamp: () => "server-now",
    mode: () => "test",
    checkRateLimit,
  };
}

function organizerDoc(): Record<string, unknown> {
  return {ownerUserId: "host-1", hostUserId: "host-1",
    hostUserIds: ["host-1", "host-2"],
    hostPermissions: {"host-2": ["money"]}};
}

function buildRequest({
  data,
  auth,
}: {
  data: Record<string, unknown> | null;
  auth?: {uid: string};
}): CallableRequest<Record<string, unknown> | null> {
  return {
    data,
    auth: auth ?
      ({uid: auth.uid, token: {}} as CallableRequest["auth"]) :
      undefined,
    rawRequest: {} as CallableRequest["rawRequest"],
    acceptsStreaming: false,
  };
}

function accountSnapshot(
  overrides: Partial<StripeAccountSnapshot> = {}
): StripeAccountSnapshot {
  return {
    id: "acct_host",
    country: "US",
    defaultCurrency: "USD",
    chargesEnabled: false,
    payoutsEnabled: false,
    detailsSubmitted: false,
    requirements: {
      currentlyDue: ["external_account"],
      pastDue: [],
      pendingVerification: [],
      disabledReason: null,
    },
    ...overrides,
  };
}

function onboarding(
  overrides: Partial<ConnectionOnboarding> = {}
): ConnectionOnboarding {
  return {
    country: "US",
    defaultCurrency: "USD",
    chargesEnabled: false,
    payoutsEnabled: false,
    detailsSubmitted: false,
    status: "pending",
    disabledReason: null,
    requirementsCurrentlyDue: ["external_account"],
    requirementsPastDue: [],
    requirementsPendingVerification: [],
    razorpayProductId: null,
    lastProviderEventId: "evt_old",
    ...overrides,
  };
}

function connectionDoc(
  overrides: Partial<OrganizerPaymentConnectionDocument> = {}
): OrganizerPaymentConnectionDocument {
  return {
    organizerId: "club-1",
    provider: "stripe", connection: "hostedOnboarding",
    mode: "test",
    status: "connecting",
    accountId: "acct_host",
    publicToken: null,
    secretVersionResource: null,
    tokenExpiresAt: null,
    webhookId: null,
    webhookUrl: null,
    webhookVerifiedAt: null,
    connectedByUid: "host-1",
    revision: 2,
    refreshLeaseUntil: null,
    createdAt: "created-at" as unknown as FirebaseFirestore.Timestamp,
    updatedAt: "updated-at" as unknown as FirebaseFirestore.Timestamp,
    disconnectedAt: null,
    lastErrorCode: null,
    onboarding: onboarding(),
    ...overrides,
  };
}

function stripeClient(overrides: Partial<StripeClient>): StripeClient {
  return {
    createConnectedAccount: async () => {
      throw new Error("createConnectedAccount should not be called.");
    },
    retrieveConnectedAccount: async () => {
      throw new Error("retrieveConnectedAccount should not be called.");
    },
    createAccountLink: async () => {
      throw new Error("createAccountLink should not be called.");
    },
    createCheckoutSession: async () => {
      throw new Error("createCheckoutSession should not be called.");
    },
    retrieveCheckoutSession: async () => {
      throw new Error("retrieveCheckoutSession should not be called.");
    },
    createRefund: async () => {
      throw new Error("createRefund should not be called.");
    },
    ...overrides,
  };
}

function isHttpsError(expectedCode: string, expectedMessage: string) {
  return (error: unknown) =>
    error instanceof HttpsError &&
    error.code === expectedCode &&
    error.message === expectedMessage;
}

class FakeFirestore {
  constructor(readonly data: Record<string, unknown>) {}

  collection(collectionPath: string) {
    return new FakeCollectionRef(this, collectionPath);
  }
}

class FakeCollectionRef {
  constructor(
    private readonly firestore: FakeFirestore,
    private readonly collectionPath: string
  ) {}

  doc(id: string) {
    return new FakeDocRef(this.firestore, this.collectionPath, id);
  }

  where(
    field: string,
    op: FirebaseFirestore.WhereFilterOp,
    value: unknown
  ) {
    return new FakeQuery(this.firestore, this.collectionPath, [{
      field,
      op,
      value,
    }]);
  }
}

class FakeQuery {
  constructor(
    private readonly firestore: FakeFirestore,
    private readonly collectionPath: string,
    private readonly filters: Array<{
      field: string;
      op: FirebaseFirestore.WhereFilterOp;
      value: unknown;
    }>,
    private readonly limitCount?: number
  ) {}

  where(
    field: string,
    op: FirebaseFirestore.WhereFilterOp,
    value: unknown
  ) {
    return new FakeQuery(
      this.firestore,
      this.collectionPath,
      [...this.filters, {field, op, value}],
      this.limitCount
    );
  }

  limit(limitCount: number) {
    return new FakeQuery(
      this.firestore,
      this.collectionPath,
      this.filters,
      limitCount
    );
  }

  async get() {
    const prefix = `${this.collectionPath}/`;
    let docs = Object.entries(this.firestore.data)
      .filter(([path]) => path.startsWith(prefix) &&
        !path.slice(prefix.length).includes("/"))
      .map(([path, data]) => new FakeQueryDocSnapshot(
        this.firestore,
        this.collectionPath,
        path.slice(prefix.length),
        data
      ))
      .filter((doc) => this.filters.every((filter) =>
        matchesFilter(doc.data(), filter)
      ));
    if (this.limitCount !== undefined) docs = docs.slice(0, this.limitCount);
    return {
      docs,
      empty: docs.length === 0,
    };
  }
}

class FakeDocRef {
  readonly path: string;

  constructor(
    private readonly firestore: FakeFirestore,
    collectionPath: string,
    readonly id: string
  ) {
    this.path = `${collectionPath}/${id}`;
  }

  async get() {
    return new FakeDocSnapshot(
      this,
      this.firestore.data[this.path]
    );
  }

  async set(data: Record<string, unknown>, options?: {merge?: boolean}) {
    this.firestore.data[this.path] = options?.merge === true ?
      {
        ...(this.firestore.data[this.path] as Record<string, unknown>),
        ...data,
      } :
      data;
  }
}

class FakeDocSnapshot {
  constructor(
    readonly ref: FakeDocRef,
    private readonly value: unknown
  ) {}

  get id(): string {
    return this.ref.id;
  }

  get exists(): boolean {
    return this.value !== undefined;
  }

  data() {
    return this.value;
  }
}

class FakeQueryDocSnapshot extends FakeDocSnapshot {
  constructor(
    firestore: FakeFirestore,
    collectionPath: string,
    id: string,
    value: unknown
  ) {
    super(new FakeDocRef(firestore, collectionPath, id), value);
  }
}

function matchesFilter(
  data: unknown,
  filter: {field: string; op: FirebaseFirestore.WhereFilterOp; value: unknown}
): boolean {
  const value = (data as Record<string, unknown>)[filter.field];
  if (filter.op === "==") return value === filter.value;
  throw new Error(`Unsupported fake query op ${filter.op}`);
}
