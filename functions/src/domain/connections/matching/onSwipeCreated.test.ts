import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {
  datingMatchIdForPair,
  onSwipeCreatedHandler,
} from "./onSwipeCreated";
import type {
  SwipeDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {DemoMetadata} from "../../../platform/records/demoMetadata";
import {buildSwipeSignalFacts} from "../../insights/marketplace/signalBuilders";
import {seededRecords} from
  "../../../platform/testing/storedRecord";

test(
  "onSwipeCreatedHandler creates a deterministic reciprocal match",
  async () => {
    const created: Record<string, unknown> = {};
    const refreshed: string[] = [];

    await onSwipeCreatedHandler(
      {
        swiperId: "user-b",
        targetId: "user-a",
        swipeData: swipe("user-b", "user-a", "event-2", "like"),
      },
      deps({
        docs: seededRecords({
          "profileDecisions/user-a/outgoing/user-b": swipe(
            "user-a",
            "user-b",
            "event-1",
            "like"
          ),
        }),
        created,
        refreshed,
      })
    );

    assert.deepEqual(created["matches/user-a_user-b"], {
      user1Id: "user-a",
      user2Id: "user-b",
      participantIds: ["user-a", "user-b"],
      eventIds: ["event-1", "event-2"],
      createdAt: "SERVER_TIMESTAMP",
      lastMessageAt: null,
      lastMessagePreview: null,
      lastMessageSenderId: null,
      unreadCounts: {"user-a": 0, "user-b": 0},
      status: "active",
      blockedBy: null,
      blockedAt: null,
      conversationType: "match",
    });
    assert.deepEqual(refreshed, ["event-2", "event-1"]);
  }
);

test(
  "onSwipeCreatedHandler never counts a deck-era like or posts its comment",
  async () => {
    const deckEraReverseDecisions: Record<string, SwipeDocument> = {
      reactionWithComment: swipe("user-a", "user-b", "event-1", "like", {
        reactionTargetId: "heroPhoto",
        reactionTargetType: "heroPhoto",
        reactionTargetLabel: "Main photo",
        comment: "Great finish-line photo.",
      }),
      commentOnly: swipe("user-a", "user-b", "event-1", "like", {
        comment: "Hi!",
      }),
      plainLikeBeforeCutoff: swipe("user-a", "user-b", "event-1", "like", {
        createdAt: timestamp("2026-11-12T12:50:03.999Z"),
      }),
      pass: swipe("user-a", "user-b", "event-1", "pass"),
    };

    for (const [label, reverse] of Object.entries(deckEraReverseDecisions)) {
      const created: Record<string, unknown> = {};
      const updated: Record<string, unknown> = {};
      const refreshed: string[] = [];
      await onSwipeCreatedHandler(
        {
          swiperId: "user-b",
          targetId: "user-a",
          swipeData: swipe("user-b", "user-a", "event-2", "like"),
        },
        deps({
          docs: seededRecords({"profileDecisions/user-a/outgoing/user-b": reverse}),
          created,
          updated,
          refreshed,
        })
      );
      assert.deepEqual(created, {}, label);
      assert.deepEqual(updated, {}, label);
      // The new current pick still refreshes its own event's scorecard.
      assert.deepEqual(refreshed, ["event-2"], label);
    }
  }
);

test(
  "onSwipeCreatedHandler ignores a newly written deck-era decision",
  async () => {
    const newDeckEraDecisions: SwipeDocument[] = [
      swipe("user-b", "user-a", "event-2", "like", {
        reactionTargetId: "heroPhoto",
        reactionTargetType: "heroPhoto",
        comment: "From an old app build.",
      }),
      swipe("user-b", "user-a", "event-2", "like", {
        createdAt: timestamp("2026-10-01T00:00:00.000Z"),
      }),
    ];
    for (const swipeData of newDeckEraDecisions) {
      const created: Record<string, unknown> = {};
      const refreshed: string[] = [];
      const signals: unknown[] = [];
      await onSwipeCreatedHandler(
        {swiperId: "user-b", targetId: "user-a", swipeData},
        deps({
          docs: seededRecords({
            "profileDecisions/user-a/outgoing/user-b": swipe(
              "user-a",
              "user-b",
              "event-1",
              "like"
            ),
          }),
          created,
          refreshed,
          signals,
        })
      );
      assert.deepEqual(created, {});
      assert.deepEqual(refreshed, []);
      assert.deepEqual(signals, []);
    }
  }
);

test(
  "onSwipeCreatedHandler matches current picks made exactly at the cutoff",
  async () => {
    const created: Record<string, unknown> = {};
    const signals: unknown[] = [];
    await onSwipeCreatedHandler(
      {
        swiperId: "user-b",
        targetId: "user-a",
        swipeData: swipe("user-b", "user-a", "event-2", "like"),
      },
      deps({
        docs: seededRecords({
          "profileDecisions/user-a/outgoing/user-b": swipe(
            "user-a",
            "user-b",
            "event-1",
            "like",
            {createdAt: timestamp("2026-11-12T12:50:04.000Z")}
          ),
        }),
        created,
        signals,
      })
    );
    assert.deepEqual(Object.keys(created), ["matches/user-a_user-b"]);
    assert.equal(signals.length, 1);
  }
);

test("onSwipeCreatedHandler appends event ids to an existing match", async (
) => {
  const created: Record<string, unknown> = {};
  const updated: Record<string, unknown> = {};
  const refreshed: string[] = [];

  await onSwipeCreatedHandler(
    {
      swiperId: "user-b",
      targetId: "user-a",
      swipeData: swipe("user-b", "user-a", "event-3", "like"),
    },
    deps({
      docs: seededRecords({
        "profileDecisions/user-a/outgoing/user-b": swipe(
          "user-a",
          "user-b",
          "event-2",
          "like"
        ),
        "matches/user-a_user-b": {eventIds: ["event-1"],
          participantIds: ["user-a", "user-b"]},
      }),
      created,
      updated,
      refreshed,
    })
  );

  assert.deepEqual(created, {});
  const matchPatch = updated["matches/user-a_user-b"] as Record<
    string,
    unknown
  >;
  assert.deepEqual(matchPatch, {
    eventIds: {arrayUnion: ["event-2", "event-3"]},
    conversationType: "match",
    organizerId: matchPatch.organizerId,
  });
  // A match has no organizer, so one left by an old inquiry is cleared.
  assert.ok(admin.firestore.FieldValue.delete().isEqual(
    matchPatch.organizerId as admin.firestore.FieldValue));
  assert.deepEqual(refreshed, ["event-3", "event-2"]);
});

test(
  "onSwipeCreatedHandler keeps a legacy Host inquiry separate from dating",
  async () => {
    const created: Record<string, unknown> = {};
    const updated: Record<string, unknown> = {};
    const legacyInquiry = {
      user1Id: "user-a",
      user2Id: "user-b",
      participantIds: ["user-a", "user-b"],
      eventIds: [],
      conversationType: "organizerHostInquiry",
      organizerId: "club-1",
      status: "active",
    };

    await onSwipeCreatedHandler(
      {
        swiperId: "user-b",
        targetId: "user-a",
        swipeData: swipe("user-b", "user-a", "event-2", "like"),
      },
      deps({
        docs: seededRecords({
          "profileDecisions/user-a/outgoing/user-b": swipe(
            "user-a",
            "user-b",
            "event-1",
            "like"
          ),
          "matches/user-a_user-b": legacyInquiry,
        }),
        created,
        updated,
      })
    );

    const opaqueId = datingMatchIdForPair("user-a", "user-b");
    const datingMatch = created[`matches/${opaqueId}`] as Record<
      string,
      unknown
    >;
    assert.equal(datingMatch.conversationType, "match");
    assert.deepEqual(datingMatch.eventIds, ["event-1", "event-2"]);
    assert.equal(updated["matches/user-a_user-b"], undefined);
    assert.equal(legacyInquiry.conversationType, "organizerHostInquiry");
    assert.equal(legacyInquiry.organizerId, "club-1");
  }
);

// A match is demo state only when both likes came from one demo run (#1217).
test(
  "onSwipeCreatedHandler marks a match demo only when both likes share a run",
  async () => {
    const demo = {demoOps: true, synthetic: true, seedPrefix: "demo_ops_2026",
      demoOpsId: "run_1", demoOpsCommand: "suvbot-world"};
    // Swipe types leave out the internal demo marker that demo writes add.
    const createMatch = async (
      swiperMarker: DemoMetadata,
      reverseMarker: DemoMetadata
    ) => {
      const created: Record<string, unknown> = {};
      await onSwipeCreatedHandler(
        {
          swiperId: "user-b",
          targetId: "user-a",
          swipeData: swipe("user-b", "user-a", "event-1", "like",
            swiperMarker as Partial<SwipeDocument>),
        },
        deps({
          docs: seededRecords({
            "profileDecisions/user-a/outgoing/user-b": swipe(
              "user-a", "user-b", "event-1", "like",
              reverseMarker as Partial<SwipeDocument>),
          }),
          created,
        })
      );
      return created["matches/user-a_user-b"] as Record<string, unknown>;
    };
    const markerOf = (match: Record<string, unknown>) =>
      Object.fromEntries(["demoOps", "synthetic", "seedPrefix", "demoOpsId",
        "demoOpsCommand", "scenario"]
        .filter((field) => field in match)
        .map((field) => [field, match[field]]));

    assert.deepEqual(markerOf(await createMatch(demo, demo)), demo);
    assert.deepEqual(markerOf(await createMatch(
      {...demo, demoOpsId: "run_2"}, demo)),
    {...demo, demoOpsId: "run_2"});
    // A real like paired with a demo one stays a real match.
    assert.deepEqual(markerOf(await createMatch({}, demo)), {});
    assert.deepEqual(markerOf(await createMatch(demo, {})), {});
    // Two demo likes from different runs and prefixes stay unmarked.
    assert.deepEqual(markerOf(await createMatch(demo, {
      ...demo, seedPrefix: "demo_beta_2026", demoOpsId: "run_9"})), {});
    // A bare synthetic flag on both sides is not a shared run.
    assert.deepEqual(markerOf(await createMatch({synthetic: true},
      {synthetic: true})), {});
    assert.deepEqual(markerOf(await createMatch({}, {})), {});
  }
);

test(
  "onSwipeCreatedHandler ignores non-reciprocal and blocked likes",
  async () => {
    const nonReciprocal: Record<string, unknown> = {};
    const refreshed: string[] = [];
    await onSwipeCreatedHandler(
      {
        swiperId: "user-a",
        targetId: "user-b",
        swipeData: swipe("user-a", "user-b", "event-1", "like"),
      },
      deps({created: nonReciprocal, refreshed})
    );
    assert.deepEqual(nonReciprocal, {});
    assert.deepEqual(refreshed, ["event-1"]);

    const blocked: Record<string, unknown> = {};
    const blockedRefreshed: string[] = [];
    await onSwipeCreatedHandler(
      {
        swiperId: "user-a",
        targetId: "user-b",
        swipeData: swipe("user-a", "user-b", "event-1", "like"),
      },
      deps({
        docs: seededRecords({
          "profileDecisions/user-b/outgoing/user-a": swipe(
            "user-b",
            "user-a",
            "event-1",
            "like"
          ),
        }),
        created: blocked,
        refreshed: blockedRefreshed,
        blocked: true,
      })
    );
    assert.deepEqual(blocked, {});
    assert.deepEqual(blockedRefreshed, []);
  }
);

function swipe(
  swiperId: string,
  targetId: string,
  eventId: string,
  direction: "like" | "pass",
  overrides: Partial<SwipeDocument> = {}
): SwipeDocument {
  return {
    swiperId,
    targetId,
    eventId,
    direction,
    createdAt: timestamp("2026-11-14T08:00:00.000Z"),
    ...overrides,
  };
}

function timestamp(iso: string): FirebaseFirestore.Timestamp {
  return admin.firestore.Timestamp.fromDate(new Date(iso));
}

function deps({
  docs = {},
  created = {},
  updated = {},
  refreshed = [],
  blocked = false,
  signals = [],
}: {
  docs?: Record<string, unknown>;
  created?: Record<string, unknown>;
  updated?: Record<string, unknown>;
  refreshed?: string[];
  blocked?: boolean;
  signals?: unknown[];
}) {
  return {
    firestore: () => firestore(docs, created, updated),
    hasBlockingRelationship: async () => blocked,
    arrayUnion: (...elements: string[]) => ({arrayUnion: elements}),
    serverTimestamp: () => "SERVER_TIMESTAMP",
    refreshScorecard: async (eventId: string) => {
      refreshed.push(eventId);
    },
    recordSwipeSignal: async (_db: unknown,
      ...pick: Parameters<typeof buildSwipeSignalFacts>) => {
      signals.push(buildSwipeSignalFacts(...pick));
    },
  } as never;
}

function firestore(
  docs: Record<string, unknown>,
  created: Record<string, unknown>,
  updated: Record<string, unknown>
) {
  return {
    collection: (collectionPath: string) => ({
      doc: (docId: string) => docRef(`${collectionPath}/${docId}`),
    }),
  };

  function docRef(path: string): unknown {
    return {
      collection: (collectionPath: string) => ({
        doc: (docId: string) => docRef(`${path}/${collectionPath}/${docId}`),
      }),
      get: async () => {
        const data = docs[path];
        return {
          exists: data !== undefined,
          data: () => data,
        };
      },
      create: async (data: unknown) => {
        if (docs[path] !== undefined || created[path] !== undefined) {
          const error = new Error("Already exists") as Error & {code: number};
          error.code = 6;
          throw error;
        }
        created[path] = data;
      },
      set: async (data: unknown) => {
        created[path] = data;
      },
      update: async (data: Record<string, unknown>) => {
        const existing = (updated[path] ?? {}) as Record<string, unknown>;
        updated[path] = {...existing, ...data};
      },
    };
  }
}
