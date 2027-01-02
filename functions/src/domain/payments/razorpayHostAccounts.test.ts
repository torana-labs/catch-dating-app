import assert from "node:assert/strict";
import test from "node:test";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {
  createRazorpayHostPaymentAccountHandler,
  refreshRazorpayHostPaymentAccountHandler,
} from "./razorpayHostAccounts";

test("creates a Razorpay Route linked account without persisting KYC data",
  async () => {
    const firestore = new FakeFirestore({
      "organizers/club-1": organizerDoc(),
    });
    const accountInputs: Record<string, unknown>[] = [];
    const stakeholderInputs: Record<string, unknown>[] = [];
    const productInputs: Record<string, unknown>[] = [];
    const settlementInputs: Record<string, unknown>[] = [];

    const result = await createRazorpayHostPaymentAccountHandler(
      request(validPayload()),
      {
        firestore: () => firestore as unknown as
          FirebaseFirestore.Firestore,
        razorpay: () => ({
          accounts: {
            create: async (input) => {
              accountInputs.push(input);
              return {id: "acc_route", status: "created"};
            },
            fetch: async () => ({id: "acc_route", status: "created"}),
          },
          stakeholders: {
            all: async () => ({items: []}),
            create: async (_accountId, input) => {
              stakeholderInputs.push(input);
              return {};
            },
          },
          products: {
            requestProductConfiguration: async (_accountId, input) => {
              productInputs.push(input);
              return {
                id: "acc_prd_route",
                activation_status: "requested",
                requirements: [],
              };
            },
            fetch: async () => ({
              id: "acc_prd_route",
              activation_status: "requested",
              requirements: [],
            }),
            edit: async (_accountId, _productId, input) => {
              settlementInputs.push(input);
              return {
                id: "acc_prd_route",
                activation_status: "under_review",
                requirements: [{field_reference: "business.pan"}],
              };
            },
          },
        }),
        serverTimestamp: () => "server-now",
        mode: () => "test",
        checkRateLimit: async (_db, uid, action) => {
          assert.equal(uid, "host-1");
          assert.equal(action, "createRazorpayHostPaymentAccount");
        },
      }
    );

    assert.deepEqual(result, {
      accountId: "acc_route",
      onboardingStatus: "pending",
    });
    assert.equal(accountInputs[0].legal_business_name, "Catch Events Pvt Ltd");
    assert.deepEqual(productInputs, [{
      product_name: "route",
      tnc_accepted: true,
    }]);
    assert.deepEqual(settlementInputs, [{
      settlements: {
        account_number: "123456789012",
        ifsc_code: "HDFC0000317",
        beneficiary_name: "Catch Events Pvt Ltd",
      },
      tnc_accepted: true,
    }]);
    assert.equal(stakeholderInputs.length, 1);

    assert.deepEqual(accountInputs[0].notes,
      {catch_organizer_id: "club-1", catch_host_uid: "host-1"});

    const stored = firestore.data[
      "organizerPaymentConnections/club-1_razorpayRoute_test"
    ] as Record<string, unknown> & {onboarding: Record<string, unknown>};
    assert.equal(stored.organizerId, "club-1");
    assert.equal(stored.provider, "razorpay");
    assert.equal(stored.mode, "test");
    assert.equal(stored.status, "connecting");
    assert.equal(stored.accountId, "acc_route");
    assert.equal(stored.connectedByUid, "host-1");
    assert.equal(stored.revision, 3);
    assert.equal(stored.connection, "linkedAccount");
    assert.equal(stored.onboarding.country, "IN");
    assert.equal(stored.onboarding.defaultCurrency, "INR");
    assert.equal(stored.onboarding.razorpayProductId, "acc_prd_route");
    assert.equal(stored.onboarding.status, "pending");
    const serialized = JSON.stringify(stored);
    for (const forbidden of [
      "businessPan", "stakeholderPan", "bankAccountNumber", "ifscCode",
      "ABCDE1234F", "123456789012", "HDFC0000317",
    ]) {
      assert.equal(serialized.includes(forbidden), false);
    }
  });

test("a host is told which detail Razorpay won't take", async () => {
  const firestore = new FakeFirestore({"organizers/club-1": organizerDoc()});
  const setUp = (thrown: unknown) => createRazorpayHostPaymentAccountHandler(
    request(validPayload()), {
      firestore: () => firestore as unknown as FirebaseFirestore.Firestore,
      razorpay: () => ({accounts: {create: async () => {
        throw thrown;
      }}}) as never,
      serverTimestamp: () => "server-now",
      mode: () => "test",
      checkRateLimit: async () => undefined,
    });
  await assert.rejects(setUp({statusCode: 400,
    error: {code: "BAD_REQUEST_ERROR", description: "Invalid business PAN."}}),
  {code: "failed-precondition",
    message: "Razorpay didn't accept this: Invalid business PAN."});
  await assert.rejects(setUp(new TypeError("no response")),
    {code: "unavailable"});
});

test("an account Razorpay already has is used only by whom it was made for",
  async () => {
    const firestore = new FakeFirestore({"organizers/club-1": organizerDoc()});
    const setUp = (madeFor: string) => createRazorpayHostPaymentAccountHandler(
      request(validPayload()), {
        firestore: () => firestore as unknown as FirebaseFirestore.Firestore,
        razorpay: () => ({
          accounts: {
            create: () => Promise.reject(Object.assign(new Error("400"), {
              statusCode: 400, error: {description: "Merchant email " +
                "already exists for account - SampleAcct0001."}})),
            fetch: async (id: string) => ({id, status: "created",
              notes: {catch_organizer_id: madeFor}}),
          },
          stakeholders: {all: async () => ({items: [{}]})},
          products: {
            requestProductConfiguration: async () =>
              ({id: "acc_prd_route", activation_status: "requested"}),
            edit: async () =>
              ({id: "acc_prd_route", activation_status: "requested"}),
          },
        }) as never,
        serverTimestamp: () => "server-now",
        mode: () => "test",
        checkRateLimit: async () => undefined,
      });
    // Otherwise a host could type another organizer's email and be paid there.
    await assert.rejects(setUp("club-2"), {code: "failed-precondition"});
    assert.equal((await setUp("club-1")).accountId, "acc_SampleAcct0001");
  });

test("retries continue the checkpointed Route account and product",
  async () => {
    const firestore = new FakeFirestore({
      "organizers/club-1": organizerDoc(),
    });
    let accountCreates = 0;
    let productRequests = 0;
    let settlementEdits = 0;
    const stakeholderItems: unknown[] = [];
    const razorpay = {
      accounts: {
        create: async () => {
          accountCreates += 1;
          return {id: "acc_route", status: "created"};
        },
        fetch: async () => ({id: "acc_route", status: "created"}),
      },
      stakeholders: {
        all: async () => ({items: stakeholderItems}),
        create: async () => {
          stakeholderItems.push({id: "sth_1"});
          return {};
        },
      },
      products: {
        requestProductConfiguration: async () => {
          productRequests += 1;
          return {
            id: "acc_prd_route",
            activation_status: "requested",
            requirements: [],
          };
        },
        fetch: async () => ({
          id: "acc_prd_route",
          activation_status: "requested",
          requirements: [],
        }),
        edit: async () => {
          settlementEdits += 1;
          if (settlementEdits === 1) {
            throw new Error("temporary settlement update failure");
          }
          return {
            id: "acc_prd_route",
            activation_status: "under_review",
            requirements: [],
          };
        },
      },
    };
    const deps = {
      firestore: () => firestore as unknown as FirebaseFirestore.Firestore,
      razorpay: () => razorpay,
      serverTimestamp: () => "server-now",
      mode: () => "test" as const,
      checkRateLimit: async () => undefined,
    };

    await assert.rejects(
      createRazorpayHostPaymentAccountHandler(request(validPayload()), deps),
      {code: "unavailable"}
    );
    assert.equal(
      (firestore.data[
        "organizerPaymentConnections/club-1_razorpayRoute_test"] as
      {onboarding: Record<string, unknown>}).onboarding.razorpayProductId,
      "acc_prd_route"
    );

    await createRazorpayHostPaymentAccountHandler(
      request(validPayload()),
      deps
    );

    assert.equal(accountCreates, 1);
    assert.equal(productRequests, 1);
    assert.equal(settlementEdits, 2);
    assert.equal(stakeholderItems.length, 1);
  });

test(
  "refresh maps Razorpay clarification requirements to restricted",
  async () => {
    const firestore = new FakeFirestore({
      "organizers/club-1": organizerDoc(),
      "organizerPaymentConnections/club-1_razorpayRoute_test": {
        organizerId: "club-1",
        provider: "razorpay", connection: "linkedAccount",
        mode: "test",
        status: "connecting",
        accountId: "acc_route",
        publicToken: null,
        secretVersionResource: null,
        tokenExpiresAt: null,
        webhookId: null,
        webhookUrl: null,
        webhookVerifiedAt: null,
        connectedByUid: "host-2",
        revision: 4,
        refreshLeaseUntil: null,
        createdAt: "created-at",
        updatedAt: "updated-at",
        disconnectedAt: null,
        lastErrorCode: null,
        onboarding: {
          country: "IN",
          defaultCurrency: "INR",
          chargesEnabled: false,
          payoutsEnabled: false,
          detailsSubmitted: true,
          status: "pending",
          disabledReason: null,
          requirementsCurrentlyDue: [],
          requirementsPastDue: [],
          requirementsPendingVerification: [],
          razorpayProductId: "acc_prd_route",
          lastProviderEventId: null,
        },
      },
    });

    const result = await refreshRazorpayHostPaymentAccountHandler(
      request({organizerId: "club-1"}),
      {
        firestore: () => firestore as unknown as FirebaseFirestore.Firestore,
        razorpay: () => ({
          accounts: {
            create: async () => ({id: "acc_route", status: "created"}),
            fetch: async () => ({id: "acc_route", status: "created"}),
          },
          stakeholders: {
            all: async () => ({items: []}),
            create: async () => ({}),
          },
          products: {
            requestProductConfiguration: async () => ({
              id: "acc_prd_route",
              activation_status: "requested",
            }),
            fetch: async () => ({
              id: "acc_prd_route",
              activation_status: "needs_clarification",
              requirements: [{field_reference: "stakeholder.kyc.pan"}],
            }),
            edit: async () => ({
              id: "acc_prd_route",
              activation_status: "requested",
            }),
          },
        }),
        serverTimestamp: () => "server-now",
        mode: () => "test",
        checkRateLimit: async () => undefined,
      }
    );

    assert.equal(result.connection?.status, "needsAttention");
    assert.equal(result.connection?.onboarding?.status, "restricted");
    assert.deepEqual(result.connection?.onboarding?.requirementsCurrentlyDue, [
      "stakeholder.kyc.pan",
    ]);
    assert.equal(result.connection?.revision, 5);
    assert.equal(result.connection?.connectedByUid, "host-2");
    assert.equal(result.connection?.createdAt, "created-at");
  }
);

test("refuses payout setup by someone who does not manage the organizer",
  async () => {
    const firestore = new FakeFirestore({
      "organizers/club-1": {ownerUserId: "host-9", hostUserId: "host-9",
        hostUserIds: ["host-9"]},
    });
    await assert.rejects(
      createRazorpayHostPaymentAccountHandler(request(validPayload()), {
        firestore: () => firestore as unknown as FirebaseFirestore.Firestore,
        razorpay: () => {
          throw new Error("Razorpay must not be called.");
        },
        serverTimestamp: () => "server-now",
        mode: () => "test",
        checkRateLimit: async () => undefined,
      }),
      (error: unknown) => error instanceof HttpsError &&
        error.code === "permission-denied"
    );
    assert.equal(
      firestore.data["organizerPaymentConnections/club-1_razorpayRoute_test"],
      undefined);
  });

function organizerDoc(): Record<string, unknown> {
  return {ownerUserId: "host-2", hostUserId: "host-2",
    hostUserIds: ["host-2", "host-1"],
    hostPermissions: {"host-1": ["money"]}};
}

function validPayload(): Record<string, unknown> {
  return {
    organizerId: "club-1",
    legalBusinessName: " Catch Events Pvt Ltd ",
    businessType: "private_limited",
    contactName: "Mira Shah",
    email: "host@example.com",
    phone: "9876543210",
    businessModel: "Curated social events",
    businessPan: "abcde1234f",
    bankAccountNumber: "123456789012",
    ifscCode: "hdfc0000317",
    beneficiaryName: "Catch Events Pvt Ltd",
    stakeholderName: "Mira Shah",
    stakeholderEmail: "mira@example.com",
    stakeholderPhone: "9876543210",
    stakeholderPan: "abcde1234f",
    stakeholderOwnershipPercent: 100,
    stakeholderIsDirector: true,
    stakeholderIsExecutive: true,
    termsAccepted: true,
  };
}

function request(data: Record<string, unknown>): CallableRequest<unknown> {
  return {
    data,
    auth: {uid: "host-1", token: {}} as CallableRequest["auth"],
    rawRequest: {} as CallableRequest["rawRequest"],
    acceptsStreaming: false,
  };
}

class FakeFirestore {
  constructor(readonly data: Record<string, unknown>) {}

  collection(path: string) {
    return new FakeCollectionRef(this, path);
  }
}

class FakeCollectionRef {
  constructor(
    private readonly firestore: FakeFirestore,
    private readonly path: string
  ) {}

  doc(id: string) {
    return new FakeDocumentRef(this.firestore, `${this.path}/${id}`);
  }

  where(field: string, _op: "==", value: unknown) {
    return new FakeQuery(this.firestore, this.path, [{field, value}]);
  }
}

class FakeQuery {
  constructor(
    private readonly firestore: FakeFirestore,
    private readonly path: string,
    private readonly filters: Array<{field: string; value: unknown}>,
    private readonly limitCount?: number
  ) {}

  where(field: string, _op: "==", value: unknown) {
    return new FakeQuery(this.firestore, this.path,
      [...this.filters, {field, value}], this.limitCount);
  }

  limit(limitCount: number) {
    return new FakeQuery(this.firestore, this.path, this.filters, limitCount);
  }

  async get() {
    const prefix = `${this.path}/`;
    let docs = Object.entries(this.firestore.data)
      .filter(([path, data]) => path.startsWith(prefix) &&
        !path.slice(prefix.length).includes("/") && isRecord(data) &&
        this.filters.every((f) => data[f.field] === f.value));
    if (this.limitCount !== undefined) docs = docs.slice(0, this.limitCount);
    return {empty: docs.length === 0, size: docs.length};
  }
}

class FakeDocumentRef {
  constructor(
    private readonly firestore: FakeFirestore,
    readonly path: string
  ) {}

  async get() {
    return new FakeDocumentSnapshot(this, this.firestore.data[this.path]);
  }

  async set(value: Record<string, unknown>, options?: {merge?: boolean}) {
    const existing = this.firestore.data[this.path];
    this.firestore.data[this.path] = options?.merge && isRecord(existing) ?
      {...existing, ...value} :
      value;
  }
}

class FakeDocumentSnapshot {
  constructor(
    readonly ref: FakeDocumentRef,
    private readonly value: unknown
  ) {}

  get exists() {
    return this.value !== undefined;
  }

  data() {
    return this.value;
  }
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}
