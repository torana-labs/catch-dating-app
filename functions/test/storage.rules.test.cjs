const fs = require("node:fs");
const path = require("node:path");
const {after, before, beforeEach, describe, it} = require("node:test");
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require("@firebase/rules-unit-testing");
const {Timestamp, doc, setDoc} = require("firebase/firestore");
const {writeOrganizerWithAccess} =
  require("./rules/organizerAccessGrantFixture.cjs");

const projectRoot = path.resolve(__dirname, "..", "..");
const firestoreRules = fs.readFileSync(
  path.join(projectRoot, "firestore.rules"),
  "utf8",
);
const storageRules = fs.readFileSync(
  path.join(projectRoot, "storage.rules"),
  "utf8",
);

const projectId = "demo-catch-rules";
const bucketUrl = `gs://${projectId}.appspot.com`;

let testEnv;

function authedStorage(uid) {
  return testEnv.authenticatedContext(uid).storage(bucketUrl);
}

function unauthenticatedStorage() {
  return testEnv.unauthenticatedContext().storage(bucketUrl);
}

function match(overrides = {}) {
  return {
    user1Id: "runner-1",
    user2Id: "runner-2",
    eventIds: ["event-1"],
    createdAt: Timestamp.fromDate(new Date("2026-05-01T10:00:00.000Z")),
    lastMessageAt: null,
    lastMessagePreview: null,
    lastMessageSenderId: null,
    unreadCounts: {"runner-1": 0, "runner-2": 0},
    status: "active",
    blockedBy: null,
    blockedAt: null,
    ...overrides,
  };
}

async function seedFirestore(pathSegments, data) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    // An organiser is never written without its access documents (#2474
    // step 3), which the organiser media rules read.
    if (pathSegments.length === 2 && pathSegments[0] === "organizers") {
      await writeOrganizerWithAccess(context.firestore(), pathSegments[1],
        data);
      return;
    }
    await setDoc(doc(context.firestore(), ...pathSegments), data);
  });
}

async function seedStorageFile(objectPath) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await context
      .storage(bucketUrl)
      .ref(objectPath)
      .putString("seeded", "raw", {contentType: "image/jpeg"});
  });
}

function uploadImage(
  storage,
  objectPath,
  {contentType = "image/jpeg", data = "image-bytes", customMetadata} = {},
) {
  return storage
    .ref(objectPath)
    .putString(data, "raw", {contentType, customMetadata});
}

function uploadChatImage(storage, objectPath, uploaderUid, options = {}) {
  return uploadImage(storage, objectPath, {
    ...options,
    customMetadata: {uploaderUid},
  });
}

describe("storage.rules", () => {
  before(async () => {
    testEnv = await initializeTestEnvironment({
      projectId,
      firestore: {
        rules: firestoreRules,
        host: process.env.FIRESTORE_EMULATOR_HOST?.split(":")[0] ?? "127.0.0.1",
        port: Number(process.env.FIRESTORE_EMULATOR_HOST?.split(":")[1] ?? 8080),
      },
      storage: {
        rules: storageRules,
        host: process.env.FIREBASE_STORAGE_EMULATOR_HOST?.split(":")[0] ?? "127.0.0.1",
        port: Number(process.env.FIREBASE_STORAGE_EMULATOR_HOST?.split(":")[1] ?? 9199),
      },
    });
  });

  beforeEach(async () => {
    await testEnv.clearFirestore();
    await testEnv.clearStorage();
  });

  after(async () => {
    await testEnv.cleanup();
  });

  describe("organizer form private objects", () => {
    it("denies direct reads and writes for an agent's contact exports", async () => {
      const exportPath = "agent-exports/organizer-1/export-1.csv";
      await seedStorageFile(exportPath);
      for (const storage of [authedStorage("host-1"), unauthenticatedStorage()]) {
        await assertFails(uploadImage(storage, exportPath));
        await assertFails(storage.ref(exportPath).getMetadata());
      }
    });

    it("denies direct reads and writes for respondent assets and exports", async () => {
      const assetPath = "organizerForms/form-1/draft-1/asset-1";
      const exportPath = "organizer-form-exports/organizer-1/export-1.csv";

      await assertFails(uploadImage(authedStorage("runner-1"), assetPath));
      await assertFails(uploadImage(unauthenticatedStorage(), assetPath));
      await assertFails(uploadImage(authedStorage("host-1"), exportPath));
      await assertFails(uploadImage(unauthenticatedStorage(), exportPath));

      await seedStorageFile(assetPath);
      await seedStorageFile(exportPath);
      await assertFails(
        authedStorage("runner-1").ref(assetPath).getMetadata(),
      );
      await assertFails(
        unauthenticatedStorage().ref(assetPath).getMetadata(),
      );
      await assertFails(
        authedStorage("host-1").ref(exportPath).getMetadata(),
      );
      await assertFails(
        unauthenticatedStorage().ref(exportPath).getMetadata(),
      );
    });
  });

  describe("programme private files", () => {
    it("denies direct reads and writes for every programme file kind", async () => {
      for (const kind of ["guestIds", "hampers", "photos", "branding"]) {
        const filePath = `programs/program-1/${kind}/asset-1`;
        await assertFails(uploadImage(authedStorage("host-1"), filePath));
        await assertFails(uploadImage(unauthenticatedStorage(), filePath));
        await seedStorageFile(filePath);
        await assertFails(authedStorage("host-1").ref(filePath).getMetadata());
        await assertFails(
          unauthenticatedStorage().ref(filePath).getMetadata(),
        );
      }
    });
  });

  describe("chat images", () => {
    it("allows active match participants to upload using user1Id/user2Id", async () => {
      await seedFirestore(["matches", "match-1"], match());

      await assertSucceeds(
        uploadChatImage(
          authedStorage("runner-1"),
          "matches/match-1/images/message-1_123.jpg",
          "runner-1",
        ),
      );
      await assertSucceeds(
        uploadChatImage(
          authedStorage("runner-2"),
          "matches/match-1/images/message-2_123.jpg",
          "runner-2",
        ),
      );
    });

    it("keeps legacy participantIds working during data backfill", async () => {
      await seedFirestore(
        ["matches", "legacy-match"],
        match({
          user1Id: null,
          user2Id: null,
          participantIds: ["runner-1", "runner-2"],
        }),
      );

      await assertSucceeds(
        uploadChatImage(
          authedStorage("runner-1"),
          "matches/legacy-match/images/message-1_123.jpg",
          "runner-1",
        ),
      );
    });

    it("denies non-participants, blocked matches, anonymous users, and non-images", async () => {
      await seedFirestore(["matches", "match-1"], match());
      await seedFirestore(
        ["matches", "blocked-match"],
        match({status: "blocked"}),
      );

      await assertFails(
        uploadChatImage(
          authedStorage("runner-3"),
          "matches/match-1/images/message-1_123.jpg",
          "runner-3",
        ),
      );
      await assertFails(
        uploadChatImage(
          authedStorage("runner-1"),
          "matches/blocked-match/images/message-1_123.jpg",
          "runner-1",
        ),
      );
      await assertFails(
        uploadChatImage(
          unauthenticatedStorage(),
          "matches/match-1/images/message-1_123.jpg",
          "runner-1",
        ),
      );
      await assertFails(
        uploadChatImage(
          authedStorage("runner-1"),
          "matches/match-1/images/message-1_123.txt",
          "runner-1",
          {contentType: "text/plain"},
        ),
      );
      await assertFails(
        uploadChatImage(
          authedStorage("runner-1"),
          "matches/match-1/images/message-1.jpg",
          "runner-1",
        ),
      );
    });

    it("requires uploader-owned metadata and forbids object updates", async () => {
      await seedFirestore(["matches", "match-1"], match());
      const objectPath = "matches/match-1/images/immutable-owner_123.jpg";

      await assertFails(
        uploadImage(
          authedStorage("runner-1"),
          "matches/match-1/images/missing-metadata_123.jpg",
        ),
      );
      await assertFails(
        uploadChatImage(
          authedStorage("runner-1"),
          "matches/match-1/images/forged-owner_123.jpg",
          "runner-2",
        ),
      );

      await assertSucceeds(
        uploadChatImage(
          authedStorage("runner-1"),
          objectPath,
          "runner-1",
        ),
      );
      await assertFails(
        uploadChatImage(
          authedStorage("runner-1"),
          objectPath,
          "runner-1",
          {data: "replacement"},
        ),
      );
    });

    it("allows only the active-match uploader to delete a chat image", async () => {
      await seedFirestore(["matches", "match-1"], match());
      const objectPath = "matches/match-1/images/delete-owner_123.jpg";

      await assertSucceeds(
        uploadChatImage(
          authedStorage("runner-1"),
          objectPath,
          "runner-1",
        ),
      );
      await assertFails(authedStorage("runner-2").ref(objectPath).delete());
      await assertSucceeds(
        authedStorage("runner-1").ref(objectPath).delete(),
      );
    });

    it("allows only participants to read chat images", async () => {
      await seedFirestore(["matches", "match-1"], match());
      await seedStorageFile("matches/match-1/images/message-1_123.jpg");

      await assertSucceeds(
        authedStorage("runner-2")
          .ref("matches/match-1/images/message-1_123.jpg")
          .getMetadata(),
      );
      await assertFails(
        authedStorage("runner-3")
          .ref("matches/match-1/images/message-1_123.jpg")
          .getMetadata(),
      );
    });

    it("denies participants from reading or writing when match status is blocked", async () => {
      await seedFirestore(
        ["matches", "blocked-match"],
        match({status: "blocked"}),
      );
      await seedStorageFile("matches/blocked-match/images/message-1_123.jpg");

      await assertFails(
        authedStorage("runner-1")
          .ref("matches/blocked-match/images/message-1_123.jpg")
          .getMetadata(),
      );
      await assertFails(
        uploadChatImage(
          authedStorage("runner-1"),
          "matches/blocked-match/images/message-2_123.jpg",
          "runner-1",
        ),
      );
    });
  });

  describe("profile photos", () => {
    it("allows owner uploads with valid filenames and the exact max size", async () => {
      const maxImageBytes = 8 * 1024 * 1024;

      await assertSucceeds(
        uploadImage(
          authedStorage("runner-1"),
          "users/runner-1/photos/0_123.jpg",
          {data: "a".repeat(maxImageBytes)},
        ),
      );
    });

    it("denies invalid profile photo writes", async () => {
      await assertFails(
        uploadImage(
          authedStorage("runner-1"),
          "users/runner-2/photos/0_123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("runner-1"),
          "users/runner-1/photos/6_123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("runner-1"),
          "users/runner-1/photos/avatar_123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("runner-1"),
          "users/runner-1/photos/1_123.jpg",
          {data: "a".repeat((8 * 1024 * 1024) + 1)},
        ),
      );
    });
  });

  describe("hosted media staging", () => {
    it("denies new client uploads to hosted media", async () => {
      await assertFails(
        uploadImage(
          authedStorage("host-1"),
          "users/host-1/hostedMedia/club_club-1_profile_123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("runner-1"),
          "users/host-1/hostedMedia/club_club-1_profile_123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          unauthenticatedStorage(),
          "users/host-1/hostedMedia/club_club-1_profile_123.jpg",
        ),
      );
    });

    it("allows public reads for hosted club and event media", async () => {
      await seedStorageFile(
        "users/host-1/hostedMedia/event_club-1_event-1_123.jpg",
      );

      await assertSucceeds(
        unauthenticatedStorage()
          .ref("users/host-1/hostedMedia/event_club-1_event-1_123.jpg")
          .getMetadata(),
      );
    });

    it("denies retired legacy club and event media paths", async () => {
      await assertFails(
        uploadImage(authedStorage("host-1"), "organizers/club-1/profile.jpg"),
      );
      await assertFails(
        uploadImage(
          authedStorage("host-1"),
          "organizers/club-1/events/event-1/photo.jpg",
        ),
      );
    });
  });

  describe("club and event media", () => {
    it("supports position-independent v2 organizer media and compensation", async () => {
      await seedFirestore(["organizers", "organizer-1"], {
        hostUserId: "owner-1",
        ownerUserId: "owner-1",
        hostUserIds: ["owner-1", "manager-1"],
      });
      const paths = [
        "organizers/organizer-1/media/position-0-media01/original.jpg",
        "organizers/organizer-1/media/position-6-media01/original.jpg",
        "organizers/organizer-1/media/position-24-media1/original.jpg",
      ];

      for (const objectPath of paths) {
        await assertSucceeds(uploadImage(authedStorage("manager-1"), objectPath));
      }
      await assertSucceeds(
        uploadImage(
          authedStorage("owner-1"),
          "organizers/organizer-1/logo/stable-logo-00001/original.jpg",
        ),
      );
      await assertFails(
        uploadImage(authedStorage("manager-1"), paths[0], {data: "replacement"}),
      );
      await assertFails(
        uploadImage(
          authedStorage("manager-1"),
          "organizers/organizer-1/media/position-0-media01/thumbnail.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("manager-1"),
          "organizers/organizer-1/media/short/original.jpg",
        ),
      );
      await assertFails(authedStorage("runner-1").ref(paths[1]).delete());
      await assertSucceeds(authedStorage("manager-1").ref(paths[1]).delete());
    });

    it("uses the organiser access documents, not team edges, for v2 organizer and event media", async () => {
      await seedFirestore(["organizers", "organizer-1"], {
        hostUserId: "owner-1",
        ownerUserId: "owner-1",
        hostUserIds: ["owner-1"],
      });
      await seedFirestore(
        ["organizerTeamMemberships", "organizer-1_manager-edge"],
        {
          organizerId: "organizer-1",
          uid: "manager-edge",
          role: "manager",
          status: "active",
        },
      );
      await seedFirestore(
        ["organizerTeamMemberships", "organizer-1_inactive-manager"],
        {
          organizerId: "organizer-1",
          uid: "inactive-manager",
          role: "manager",
          status: "inactive",
        },
      );
      await seedFirestore(["events", "event-1"], {
        organizerId: "organizer-1",
      });

      // A team edge alone grants nothing (#2474 step 3); the owner, whose
      // access document the organiser write carries, uploads.
      await assertFails(
        uploadImage(
          authedStorage("manager-edge"),
          "organizers/organizer-1/media/team-media-00001/original.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("manager-edge"),
          "events/event-1/media/team-event-00001/original.jpg",
        ),
      );
      await assertSucceeds(
        uploadImage(
          authedStorage("owner-1"),
          "organizers/organizer-1/media/team-media-00002/original.jpg",
        ),
      );
      await assertSucceeds(
        uploadImage(
          authedStorage("owner-1"),
          "events/event-1/media/team-event-00002/original.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("inactive-manager"),
          "organizers/organizer-1/media/inactive-media-01/original.jpg",
        ),
      );
    });

    it("keeps v2 thumbnails server-only and publicly readable", async () => {
      const original =
        "events/event-1/media/public-event-001/original.jpg";
      const thumbnail =
        "events/event-1/media/public-event-001/thumbnail.jpg";
      await seedStorageFile(original);
      await seedStorageFile(thumbnail);

      await assertSucceeds(
        unauthenticatedStorage().ref(original).getMetadata(),
      );
      await assertSucceeds(
        unauthenticatedStorage().ref(thumbnail).getMetadata(),
      );
      await assertFails(authedStorage("host-1").ref(thumbnail).delete());
    });

    it("allows authorized rollback deletes on released media paths", async () => {
      await seedFirestore(["organizers", "organizer-1"], {
        ownerUserId: "owner-1",
        hostUserIds: ["owner-1"],
      });
      await seedFirestore(["events", "event-1"], {
        organizerId: "organizer-1",
      });
      await seedStorageFile("users/runner-1/photos/0_123.jpg");
      await seedStorageFile("organizers/organizer-1/photos/0_123.jpg");
      await seedStorageFile("events/event-1/photos/0_123.jpg");

      await assertSucceeds(
        authedStorage("runner-1").ref("users/runner-1/photos/0_123.jpg").delete(),
      );
      await assertSucceeds(
        authedStorage("owner-1")
          .ref("organizers/organizer-1/photos/0_123.jpg")
          .delete(),
      );
      await assertSucceeds(
        authedStorage("owner-1").ref("events/event-1/photos/0_123.jpg").delete(),
      );
    });

    it("lets a host change page and event photos only while the owner does", async () => {
      // Its own paths: the emulator's clearStorage keeps earlier objects
      // visible to rules, which would turn a create into an overwrite.
      const page = (n) => `organizers/organizer-team/logo/${n}.jpg`;
      const event = (n) => `events/event-team/photos/0_${n}.jpg`;
      await seedFirestore(["organizers", "organizer-team"], {
        hostUserId: "owner-1", ownerUserId: "owner-1",
        hostUserIds: ["owner-1", "page-1", "events-1", "door-1", "new-1"],
        hostPermissions: {"page-1": ["page"], "events-1": ["events"],
          "door-1": ["door", "money"]},
      });
      await seedFirestore(["events", "event-team"], {organizerId: "organizer-team"});
      let n = 100;
      for (const [uid, onPage, onEvent] of [["owner-1", true, true],
        ["page-1", true, true], ["events-1", false, true],
        ["door-1", false, false], ["new-1", false, false]]) {
        n += 1;
        await (onPage ? assertSucceeds : assertFails)(
          uploadImage(authedStorage(uid), page(n)));
        await (onEvent ? assertSucceeds : assertFails)(
          uploadImage(authedStorage(uid), event(n)));
      }
    });

    it("allows organizer managers to upload canonical organizer media", async () => {
      await seedFirestore(["organizers", "organizer-1"], {
        hostUserId: "owner-1",
        ownerUserId: "owner-1",
        hostUserIds: ["owner-1", "manager-1"],
      });

      await assertSucceeds(
        uploadImage(
          authedStorage("manager-1"),
          "organizers/organizer-1/photos/0_123.jpg",
        ),
      );
      await assertSucceeds(
        uploadImage(
          authedStorage("owner-1"),
          "organizers/organizer-1/logo/123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("runner-1"),
          "organizers/organizer-1/photos/0_123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("manager-1"),
          "organizers/organizer-1/photos/6_123.jpg",
        ),
      );
    });

    it("allows organizer hosts to upload organizer photos and logos", async () => {
      await seedFirestore(["organizers", "club-1"], {
        hostUserId: "owner-1",
        ownerUserId: "owner-1",
        hostUserIds: ["owner-1", "host-1"],
      });

      await assertSucceeds(
        uploadImage(authedStorage("host-1"), "organizers/club-1/photos/0_123.jpg"),
      );
      await assertSucceeds(
        uploadImage(authedStorage("owner-1"), "organizers/club-1/logo/123.jpg"),
      );
      await assertFails(
        uploadImage(authedStorage("runner-1"), "organizers/club-1/photos/0_123.jpg"),
      );
      await assertFails(
        uploadImage(
          authedStorage("host-1"),
          "organizers/club-1/logo/123.txt",
          {contentType: "text/plain"},
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("host-1"),
          "organizers/club-1/photos/6_123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("owner-1"),
          "organizers/club-1/logo/logo_123.jpg",
        ),
      );
    });

    it("allows event organizer hosts to upload event photos after event creation", async () => {
      await seedFirestore(["organizers", "club-1"], {
        hostUserId: "owner-1",
        ownerUserId: "owner-1",
        hostUserIds: ["owner-1", "host-1"],
      });
      await seedFirestore(["events", "event-1"], {organizerId: "club-1"});

      await assertSucceeds(
        uploadImage(authedStorage("host-1"), "events/event-1/photos/0_123.jpg"),
      );
      await assertFails(
        uploadImage(
          authedStorage("host-1"),
          "events/missing-event/photos/0_123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("runner-1"),
          "events/event-1/photos/0_123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("host-1"),
          "events/event-1/photos/6_123.jpg",
        ),
      );
      await assertFails(
        uploadImage(
          authedStorage("host-1"),
          "events/event-1/photos/photo_123.jpg",
        ),
      );
    });

    it("allows public reads for organizer logos and event photos", async () => {
      await seedStorageFile("organizers/club-1/logo/123.jpg");
      await seedStorageFile("organizers/club-1/logoThumbnails/123.jpg");
      await seedStorageFile("organizers/organizer-1/logo/123.jpg");
      await seedStorageFile(
        "organizers/organizer-1/logoThumbnails/123.jpg",
      );
      await seedStorageFile("events/event-1/photos/0_123.jpg");

      await assertSucceeds(
        unauthenticatedStorage().ref("organizers/club-1/logo/123.jpg").getMetadata(),
      );
      await assertSucceeds(
        unauthenticatedStorage()
          .ref("organizers/club-1/logoThumbnails/123.jpg")
          .getMetadata(),
      );
      await assertSucceeds(
        unauthenticatedStorage()
          .ref("organizers/organizer-1/logo/123.jpg")
          .getMetadata(),
      );
      await assertSucceeds(
        unauthenticatedStorage()
          .ref("organizers/organizer-1/logoThumbnails/123.jpg")
          .getMetadata(),
      );
      await assertSucceeds(
        unauthenticatedStorage()
          .ref("events/event-1/photos/0_123.jpg")
          .getMetadata(),
      );
    });
  });

  describe("event host photos", () => {
    const photoId = "hostPhoto0000000001";
    const stagedPath = `events/event-1/hostPhotoUploads/${photoId}/original.jpg`;

    function uploadHostPhoto(uid, objectPath = stagedPath, options = {}) {
      return uploadImage(authedStorage(uid), objectPath, {
        ...options,
        customMetadata: options.customMetadata ?? {uploaderUid: uid},
      });
    }

    async function seedStartedEvent() {
      await seedFirestore(["organizers", "club-1"], {
        hostUserId: "owner-1",
        ownerUserId: "owner-1",
        hostUserIds: ["owner-1", "host-1"],
      });
      await seedFirestore(["organizerTeamMemberships", "club-1_manager-edge"], {
        organizerId: "club-1",
        uid: "manager-edge",
        role: "manager",
        status: "active",
      });
      await seedFirestore(["organizerTeamMemberships", "club-1_removed-1"], {
        organizerId: "club-1",
        uid: "removed-1",
        role: "manager",
        status: "removed",
      });
      await seedFirestore(["events", "event-1"], {
        organizerId: "club-1",
        startTime: Timestamp.fromMillis(Date.now() - 60 * 1000),
      });
      await seedFirestore(["eventBookings", "event-1_guest-1"], {
        eventId: "event-1",
        uid: "guest-1",
        status: "attended",
      });
    }

    it("allows the host team to stage JPEG and PNG originals after the event starts", async () => {
      await seedStartedEvent();

      await assertSucceeds(uploadHostPhoto("owner-1"));
      await assertSucceeds(uploadHostPhoto(
        "host-1",
        "events/event-1/hostPhotoUploads/hostPhoto0000000002/original.png",
        {contentType: "image/png"},
      ));
      // A team edge alone is not organiser management (#2474 step 3).
      await assertFails(uploadHostPhoto(
        "manager-edge",
        "events/event-1/hostPhotoUploads/hostPhoto0000000003/original.jpeg",
      ));
      await assertSucceeds(uploadHostPhoto(
        "host-1",
        "events/event-1/hostPhotoUploads/hostPhoto0000000004/original.jpg",
        {data: "x".repeat(8 * 1024 * 1024)},
      ));
    });

    it("denies staging before the event starts or without a start time", async () => {
      await seedStartedEvent();
      await seedFirestore(["events", "event-later"], {
        organizerId: "club-1",
        startTime: Timestamp.fromMillis(Date.now() + 60 * 60 * 1000),
      });
      await seedFirestore(["events", "event-unscheduled"], {
        organizerId: "club-1",
      });

      await assertFails(uploadHostPhoto(
        "owner-1",
        `events/event-later/hostPhotoUploads/${photoId}/original.jpg`,
      ));
      await assertFails(uploadHostPhoto(
        "owner-1",
        `events/event-unscheduled/hostPhotoUploads/${photoId}/original.jpg`,
      ));
    });

    it("denies guests, strangers, removed managers, signed-out users and missing events", async () => {
      await seedStartedEvent();

      await assertFails(uploadHostPhoto("guest-1"));
      await assertFails(uploadHostPhoto("stranger-1"));
      await assertFails(uploadHostPhoto("removed-1"));
      await assertFails(uploadImage(unauthenticatedStorage(), stagedPath, {
        customMetadata: {uploaderUid: "owner-1"},
      }));
      await assertFails(uploadHostPhoto(
        "owner-1",
        `events/missing-event/hostPhotoUploads/${photoId}/original.jpg`,
      ));
    });

    it("lets a guest who came stage a photo under their own account only", async () => {
      await seedStartedEvent();
      await seedFirestore(["eventRuntimeParticipants", "event-1_door-1"], {
        eventId: "event-1", uid: "door-1", accessStatus: "ready",
      });
      await seedFirestore(["eventRuntimeParticipants", "event-1_door-2"], {
        eventId: "event-1", uid: "door-2", accessStatus: "pending",
      });
      await seedFirestore(["eventBookings", "event-1_booked-1"], {
        eventId: "event-1", uid: "booked-1", status: "signedUp",
      });
      const guestPath = (uid, fileName = "original.jpg") =>
        `events/event-1/guestPhotoUploads/${uid}/${photoId}/${fileName}`;

      await assertSucceeds(uploadHostPhoto("guest-1", guestPath("guest-1")));
      await assertSucceeds(uploadHostPhoto("door-1", guestPath("door-1")));
      for (const uid of ["door-2", "booked-1", "stranger-1"]) {
        await assertFails(uploadHostPhoto(uid, guestPath(uid)));
      }
      await assertFails(uploadHostPhoto("door-1", guestPath("guest-1", "original.png"),
        {contentType: "image/png"}));
      await assertFails(uploadHostPhoto("guest-1", guestPath("guest-1", "holiday.jpg")));
      await assertFails(uploadHostPhoto("guest-1", guestPath("guest-1", "original.png"),
        {contentType: "image/gif"}));
      await assertFails(uploadHostPhoto("guest-1", guestPath("guest-1", "original.jpeg"),
        {customMetadata: {uploaderUid: "door-1"}}));
      await assertFails(authedStorage("guest-1").ref(guestPath("guest-1")).getMetadata());
    });

    it("denies uploads that break the type, size, name or uploader binding", async () => {
      await seedStartedEvent();

      await assertFails(uploadHostPhoto("owner-1", stagedPath, {
        contentType: "image/gif",
      }));
      await assertFails(uploadHostPhoto("owner-1", stagedPath, {
        contentType: "image/heic",
      }));
      await assertFails(uploadHostPhoto("owner-1", stagedPath, {
        contentType: "application/pdf",
      }));
      await assertFails(uploadHostPhoto("owner-1", stagedPath, {
        data: "x".repeat(8 * 1024 * 1024 + 1),
      }));
      await assertFails(uploadHostPhoto("owner-1", stagedPath, {
        customMetadata: {uploaderUid: "host-1"},
      }));
      await assertFails(uploadHostPhoto("owner-1", stagedPath, {
        customMetadata: {},
      }));
      await assertFails(uploadHostPhoto(
        "owner-1",
        `events/event-1/hostPhotoUploads/${photoId}/display.jpg`,
      ));
      await assertFails(uploadHostPhoto(
        "owner-1",
        "events/event-1/hostPhotoUploads/short/original.jpg",
      ));
    });

    it("denies reads, overwrites and deletes of staged originals", async () => {
      await seedStartedEvent();
      // Its own object: the emulator's clearStorage keeps earlier objects
      // visible to rules, which would turn this create into an overwrite.
      const objectPath =
        "events/event-1/hostPhotoUploads/hostPhoto0000000005/original.jpg";
      await assertSucceeds(uploadHostPhoto("owner-1", objectPath));

      await assertFails(authedStorage("owner-1").ref(objectPath).getMetadata());
      await assertFails(authedStorage("guest-1").ref(objectPath).getMetadata());
      await assertFails(uploadHostPhoto("owner-1", objectPath));
      await assertFails(authedStorage("owner-1").ref(objectPath).delete());
    });

    it("keeps re-encoded photos server-only for every reader and writer", async () => {
      await seedStartedEvent();
      const displayPath = `events/event-1/hostPhotos/${photoId}/display.jpg`;
      const thumbnailPath = `events/event-1/hostPhotos/${photoId}/thumbnail.jpg`;
      await seedStorageFile(displayPath);
      await seedStorageFile(thumbnailPath);

      for (const uid of ["owner-1", "manager-edge", "guest-1", "stranger-1"]) {
        await assertFails(authedStorage(uid).ref(displayPath).getMetadata());
        await assertFails(authedStorage(uid).ref(thumbnailPath).getDownloadURL());
        await assertFails(authedStorage(uid).ref(displayPath).delete());
      }
      await assertFails(unauthenticatedStorage().ref(displayPath).getMetadata());
      await assertFails(uploadHostPhoto("owner-1", displayPath));
      await assertFails(uploadHostPhoto(
        "owner-1",
        `events/event-1/hostPhotos/hostPhoto0000000009/display.jpg`,
      ));
    });
  });
});
