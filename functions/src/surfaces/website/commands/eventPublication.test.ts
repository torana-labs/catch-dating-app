import assert from "node:assert/strict";
import test from "node:test";
import {prepareNewEventSuccessPlan} from
  "../../../domain/live/eventSuccessPlan";
import {publicationDependencies} from "./eventPublication";

test("the deployed publish step builds the event's live plan", () => {
  const service = publicationDependencies.service(
    {} as FirebaseFirestore.Firestore);
  assert.equal(service.prepareNewPlan, prepareNewEventSuccessPlan);
  assert.ok(service.assertBasicsEditable);
});
