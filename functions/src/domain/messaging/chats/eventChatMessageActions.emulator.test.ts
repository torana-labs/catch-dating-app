import {getEmulatorFirestore} from "../../../platform/testing/emulatorFirestore";
import assert from "node:assert/strict";
import test from "node:test";
import {randomUUID} from "node:crypto";
import {deleteApp, initializeApp} from "firebase-admin/app";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {updateEventChatAccessHandler as access} from "./eventChatAccess";
import {sendEventChatMessageHandler as send} from "./eventChatMessages";
import {actOnEventChatMessageHandler as act} from "./eventChatMessageActions";
import {chatHash} from "./eventChatMessageShared";
import {listEventChatMessagesHandler as list} from "./listEventChatMessages";
import {checkRateLimit, type RateLimitConfig} from
  "../../../platform/callables/rateLimit";
import {blockDocId} from "../../safety/blocking";
import {reportRateLimit, type ReportingDeps, restrictAfterReport} from
  "../../safety/reporting";
import {DEFAULT_SAFETY_REASONS, DEFAULT_SAFETY_SETTINGS} from
  "../../safety/safetyPolicy";
import type {ActOnEventChatMessageCallableResponse} from
  "../../../platform/generated/actOnEventChatMessageCallableResponse";
import {contractValidator} from "../../../platform/testing/contractTestValidators";

const valid =
  contractValidator<ActOnEventChatMessageCallableResponse>(
    "ActOnEventChatMessageCallableResponse"
  );

const emulator = process.env.FIRESTORE_EMULATOR_HOST;
test("message safety actions enforce authority and replay boundaries",
  {skip: !emulator}, async (t) => {
    assert.match(emulator!, /^(127\.0\.0\.1|localhost):[0-9]+$/u);
    const suffix = randomUUID();
    const eventId = `event-${suffix}`;
    const organizerId = `org-${suffix}`;
    const host = `host-${suffix}`;
    const person = `person-${suffix}`;
    const app = initializeApp({projectId: "demo-catch-form-payments"}, suffix);
    const db = getEmulatorFirestore(app);
    const now = Timestamp.now();
    // The newest step against someone, and how often one was asked for.
    let asked = 0;
    const reporting = {firestore: () => db, now: () => now,
      accountActions: {firestore: () => db, now: () => now,
        newActionId: () => assert.fail("A report names its own step."),
      }} as unknown as ReportingDeps;
    const deps = {db: () => db, now: () => now,
      rateLimit: async () => undefined,
      afterReport: (reportId: string) => {
        asked += 1;
        return restrictAfterReport(reporting, reportId);
      }};
    const refs: FirebaseFirestore.DocumentReference[] = [];
    const ref = (collection: string, id: string) => db.collection(collection)
      .doc(id);
    const put = async (collection: string, id: string, value: object) => {
      const doc = ref(collection, id);
      refs.push(doc);
      await doc.set(value);
      return doc;
    };
    const request = (uid: string, data: object) => ({auth: {uid,
      token: {phone_number: "+919000000001"}},
    data: {eventId, expectedUid: uid, ...data}}) as CallableRequest<unknown>;
    const command = (uid: string, messageId: string, action: string,
      reasonCode: string | null = null) => request(uid, {
      messageId, action, reasonCode, requestId: randomUUID()});
    const report = (uid: string, req: CallableRequest<unknown>) =>
      ref("reports", chatHash(["messageAction", uid,
        (req.data as {requestId: string}).requestId]));
    const notice = (uid: string) => db.collection("accountSafetyNotices")
      .doc(uid).collection("items");
    const page = (uid = person) => list({auth: {uid}, data: {
      eventId, limit: 30, beforeSequence: null,
    }} as CallableRequest<unknown>, deps);
    const change = (uid: string, action: string) => access(request(uid, {
      action, expectedRevision: 0, requestId: randomUUID(),
      termsVersion: action === "join" ? "event-chat-v1" : null,
    }), deps);
    try {
      await put("events", eventId, {organizerId, name: "Demo event",
        status: "active"});
      const organizer = await put("organizers", organizerId,
        {ownerUserId: host, hostUserId: host,
          hostUserIds: [], hostProfiles: []});
      const participation = await put("eventBookings",
        `${eventId}_${person}`, {eventId, organizerId, uid: person,
          status: "signedUp"});
      for (const uid of [host, person]) {
        await put("users", uid, {displayName: uid === host ? "Host" : "Sara",
          profileClaimedAt: now, profileComplete: false});
      }
      await change(host, "open");
      await change(host, "join");
      await change(person, "join");
      const welcome = await send(request(host, {text: "Welcome",
        replyToMessageId: null, requestId: randomUUID()}), deps);
      const reply = await send(request(person, {text: "Thank you",
        replyToMessageId: welcome.messageId, requestId: randomUUID()}), deps);
      await t.test("self and wrong-actor actions are denied", async () => {
        for (const req of [
          command(person, reply.messageId, "report", "spam"),
          command(person, reply.messageId, "block"),
          command(person, welcome.messageId, "remove"),
          request(person, {messageId: welcome.messageId, action: "block",
            reasonCode: null, requestId: randomUUID(), expectedUid: host}),
        ]) {
          await assert.rejects(act(req, deps), {code: "permission-denied"});
        }
        for (const req of [command(person, welcome.messageId, "report"),
          command(person, welcome.messageId, "block", "spam")]) {
          await assert.rejects(act(req, deps), {code: "invalid-argument"});
        }
      });
      await t.test("reports are private and idempotent", async () => {
        const req = command(person, welcome.messageId, "report", "harassment");
        const results = await Promise.all([act(req, deps), act(req, deps)]);
        assert.ok(results.every((result) => valid(result)));
        assert.deepEqual(results.map((result) => result.replayed).sort(),
          [false, true]);
        const reports = await db.collection("reports")
          .where("reporterUserId", "==", person).get();
        assert.equal(reports.size, 1);
        const stored = reports.docs[0].data();
        refs.push(reports.docs[0].ref);
        assert.equal(stored.targetUserId, host);
        assert.equal(stored.contextId,
          `eventChatMessages/${welcome.messageId}`);
        assert.equal(stored.reasonCode, "harassment");
        assert.equal(stored.text, undefined);
        assert.equal(stored.severity, "standard");
        assert.equal(stored.reporterRole, "guest");
        assert.equal(stored.firstLookDueAt.toMillis(),
          now.toMillis() + 24 * 3600_000);
        const notices = await notice(person).get();
        assert.deepEqual(notices.docs.map((doc) => doc.id),
          [`report-received-${reports.docs[0].id}`]);
        assert.equal((await ref("accountSafetyStates", host).get()).exists,
          false);
        assert.equal((await page()).messages.at(-1)?.available, true);
        await assert.rejects(act({...req, data: {
          ...req.data as object, reasonCode: "spam"}}, deps),
        {code: "already-exists"});
      });
      await t.test("every listed reason and every earlier one is taken",
        async () => {
          await ref("safetySettings", "current").set({
            ...DEFAULT_SAFETY_SETTINGS, schemaVersion: 1, updatedAt: now,
            updatedByUid: host, restrictOnSevereReport: false});
          const earlier = {harassment: "harassment", spam: "spam",
            inappropriate: "inappropriate_content", other: "other"};
          const codes = new Map([...DEFAULT_SAFETY_REASONS.map(
            ({code}) => [code, code] as const), ...Object.entries(earlier)]);
          for (const [sent, filed] of codes) {
            const req = command(person, welcome.messageId, "report", sent);
            assert.equal((await act(req, deps)).applied, true);
            const stored = (await report(person, req).get()).data()!;
            const listed = DEFAULT_SAFETY_REASONS.find(
              ({code}) => code === filed)!;
            assert.equal(stored.reasonCode, filed);
            assert.equal(stored.severity,
              listed.severe ? "severe" : "standard");
            assert.equal(stored.takedownDueAt !== null, listed.takedown);
          }
          // Switched off in Admin: filed, and nobody is restricted.
          assert.equal((await ref("accountSafetyStates", host).get()).exists,
            false);
          await ref("safetySettings", "current").delete();
          for (const bad of ["", "No Such Reason", "x".repeat(65)]) {
            await assert.rejects(act(command(person, welcome.messageId,
              "report", bad), deps), {code: "invalid-argument"});
          }
        });
      await t.test("a serious report restricts once, whatever gets lost",
        async () => {
          const standing = ref("accountSafetyStates", host);
          const steps = () => db.collection("accountSafetyActions")
            .where("uid", "==", host).get();
          const req = command(person, welcome.messageId, "report", "threats");
          // The server stops right after the report is saved.
          await assert.rejects(act(req, {...deps, afterReport: async () => {
            throw new Error("stopped");
          }}));
          assert.equal((await report(person, req).get()).exists, true);
          assert.equal((await standing.get()).exists, false);
          // The app asks again, twice at the same moment.
          asked = 0;
          const again = await Promise.all([act(req, deps), act(req, deps)]);
          assert.ok(again.every(({replayed}) => replayed));
          assert.equal(asked, 2);
          assert.equal((await standing.get()).data()?.level, "restricted");
          const taken = await steps();
          assert.equal(taken.size, 1);
          assert.equal(taken.docs[0].data().appealable, true);
          assert.equal((await report(person, req).get()).data()?.actionIds
            .length, 1);
          assert.equal((await notice(host).get()).size, 1);
          // Staff lift it; a late retry must not bring it back.
          await standing.update({level: "none",
            messaging: {held: false, until: null}, activeActionIds: []});
          await taken.docs[0].ref.update({status: "lifted"});
          assert.equal((await act(req, deps)).replayed, true);
          assert.equal((await standing.get()).data()?.level, "none");
          assert.equal((await steps()).size, 1);
          // The same id for another reason is a different request.
          await assert.rejects(act({...req, data: {
            ...req.data as object, reasonCode: "spam"}}, deps),
          {code: "already-exists"});
        });
      await t.test("the sixth report in a minute files nothing", async () => {
        // The real counter, over a day: a minute could end mid-test.
        const perDay = ((store: typeof db, uid: string, action: string,
          limit: RateLimitConfig) => checkRateLimit(store, uid, action,
          {...limit, windowMs: 24 * 3600_000})) as typeof checkRateLimit;
        const limited = {...deps, rateLimit: perDay};
        const filed = async () => (await db.collection("reports")
          .where("reporterUserId", "==", person).get()).size;
        const before = await filed();
        // Two about a person, then three from the chat.
        for (let i = 0; i < 2; i++) {
          await perDay(db, person, "reportUser", reportRateLimit);
        }
        for (let i = 0; i < 3; i++) {
          await act(command(person, welcome.messageId, "report", "spam"),
            limited);
        }
        const sixth = command(person, welcome.messageId, "report", "spam");
        await assert.rejects(act(sixth, limited),
          {code: "resource-exhausted"});
        assert.equal(await filed(), before + 3);
        assert.equal((await report(person, sixth).get()).exists, false);
        // Blocking still works: it has a limit of its own.
        const block = ref("blocks", blockDocId(person, host));
        await act(command(person, welcome.messageId, "block"), limited);
        assert.equal((await block.get()).exists, true);
        await block.delete();
      });
      await t.test("blocks hide both ways", async () => {
        const req = command(person, welcome.messageId, "block");
        await act(req, deps);
        const block = ref("blocks", blockDocId(person, host));
        refs.push(block);
        const own = await page();
        assert.equal(own.messages.at(-1)?.available, false);
        assert.equal(own.messages[0].reply?.available, false);
        assert.equal((await page(host)).messages[0].available, false);
        await block.delete();
        assert.equal((await act(req, deps)).replayed, true);
        assert.equal((await block.get()).exists, false);
        assert.equal((await page()).messages.at(-1)?.available, true);
      });
      await t.test("current admission and authority are required", async () => {
        await participation.update({status: "cancelled"});
        await assert.rejects(act(command(person, welcome.messageId,
          "report", "spam"), deps), {code: "permission-denied"});
        await participation.update({status: "signedUp"});
        await organizer.update({ownerUserId: "other", hostUserId: "other"});
        await assert.rejects(
          act(command(host, reply.messageId, "remove"), deps),
          {code: "permission-denied"});
        await organizer.update({ownerUserId: host, hostUserId: host});
      });
      await t.test("removals redact content and reply previews", async () => {
        const req = command(host, welcome.messageId, "remove");
        await act(req, deps);
        const current = await page();
        assert.equal(current.messages.at(-1)?.available, false);
        assert.equal(current.messages.at(-1)?.text, null);
        assert.equal(current.messages[0].reply?.available, false);
        assert.equal(current.messages[0].reply?.text, null);
        assert.equal((await act(req, deps)).replayed, true);
        await act(command(host, reply.messageId, "remove"), deps);
        assert.ok((await page()).messages.every((row) => !row.available));
        const deleted = await put("deletedUsers", host, {status: "processing"});
        await assert.rejects(act(req, deps), {code: "permission-denied"});
        await deleted.delete();
      });
    } finally {
      const batch = db.batch();
      for (const collection of ["eventChatMemberships", "eventChatMessages"]) {
        const docs = await db.collection(collection)
          .where("eventId", "==", eventId).get();
        for (const doc of docs.docs) batch.delete(doc.ref);
      }
      for (const [collection, field] of [["reports", "reporterUserId"],
        ["accountSafetyActions", "uid"]] as const) {
        const docs = await db.collection(collection)
          .where(field, "in", [host, person]).get();
        for (const doc of docs.docs) batch.delete(doc.ref);
      }
      for (const uid of [host, person]) {
        for (const doc of (await notice(uid).get()).docs) batch.delete(doc.ref);
        batch.delete(ref("accountSafetyStates", uid));
      }
      for (const doc of [...refs, ref("eventChatRooms", eventId)]) {
        batch.delete(doc);
      }
      await batch.commit();
      await deleteApp(app);
    }
  });
