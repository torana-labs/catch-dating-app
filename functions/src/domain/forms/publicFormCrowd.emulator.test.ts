import assert from "node:assert/strict";
import {randomUUID} from "node:crypto";
import test from "node:test";
import {deleteApp, initializeApp} from "firebase-admin/app";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {getEmulatorFirestore} from
  "../../platform/testing/emulatorFirestore";
import {createFormPaymentFixture} from
  "./formPayments/formPaymentTestStore";
import {beginOrganizerFormResponseHandler, getPublicOrganizerFormHandler} from
  "./organizerFormResponses";

const enabled = Boolean(process.env.FIRESTORE_EMULATOR_HOST);
// More than the 20 starts a minute that one form used to allow.
const guests = 40;

test("a room full of guests on one network opens and starts one form at once",
  {skip: !enabled}, async () => {
    const projectId = `demo-catch-crowd-${randomUUID().slice(0, 8)}`;
    const app = initializeApp({projectId}, projectId);
    const db = getEmulatorFirestore(app);
    const {form, version} = createFormPaymentFixture();
    const definition = {...version.definition};
    delete definition.payment;
    definition.identityPolicy = "anonymous";
    definition.availability.responseLimit = null;
    const publicFormId = form.publicFormId;
    const deps = {firestore: () => db, checkRateLimit,
      timestamp: () => Timestamp.now(), storageBucket: () => {
        throw new Error("No uploads");
      }};
    const from = (data: object) => ({data, rawRequest: {
      headers: {"x-forwarded-for": "192.0.2.1"}},
    }) as unknown as CallableRequest<unknown>;
    try {
      await db.doc("organizers/org").set({name: "Demo Organizer"});
      await db.doc("organizerForms/form").set({...form});
      await db.doc("organizerFormVersions/version")
        .set({...version, definition});
      const enter = async (guest: number) => {
        await getPublicOrganizerFormHandler(
          from({publicFormId, sourceToken: null}), deps);
        return beginOrganizerFormResponseHandler(from({publicFormId,
          sourceToken: null, requestId: `guest-request-${1000 + guest}`}),
        deps);
      };
      const started = await Promise.all(
        Array.from({length: guests}, (_, guest) => enter(guest)));
      assert.equal(new Set(started.map(({draftId}) => draftId)).size, guests);
      // The same request again, after its answer got lost, is the same draft.
      assert.equal((await enter(0)).draftId, started[0].draftId);
      const [aggregate] = (await db.collection("organizerFormAggregates")
        .get()).docs;
      assert.equal(aggregate.data().starts, guests);
      assert.equal(aggregate.data().opens, guests + 1);
    } finally {
      await deleteApp(app);
    }
  });
