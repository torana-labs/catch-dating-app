import assert from "node:assert/strict";
import test from "node:test";
import {HttpsError} from "firebase-functions/v2/https";
import type {EventDocument} from "../../platform/generated/firestoreAdminTypes";
import {requireCatchBookingAuthority} from "./eventOrigin";

test("Catch booking requires explicit Catch authority", () => {
  assert.throws(
    () => requireCatchBookingAuthority({
      eventOrigin: {bookingAuthority: "external"},
    } as EventDocument),
    (error) => error instanceof HttpsError &&
      error.code === "failed-precondition"
  );
  assert.doesNotThrow(() => requireCatchBookingAuthority({
    publicationState: "published",
    eventOrigin: {bookingAuthority: "catch"},
  } as EventDocument));
  assert.throws(
    () => requireCatchBookingAuthority({} as EventDocument),
    (error) => error instanceof HttpsError &&
      error.code === "failed-precondition"
  );
});

test("private setup cannot book even with legacy Catch provenance", () => {
  for (const state of [{publicationState: "private"},
    {publicationState: null}, {setupRevision: 1}]) {
    assert.throws(() => requireCatchBookingAuthority({
      ...state, eventOrigin: {bookingAuthority: "catch"},
    } as unknown as EventDocument), (error) => error instanceof HttpsError &&
      error.code === "failed-precondition");
  }
});

test("tickets sold elsewhere keep Catch booking closed", () => {
  assert.throws(() => requireCatchBookingAuthority({
    publicationState: "published",
    eventOrigin: {bookingAuthority: "catch"},
    externalBooking: {provider: "luma", url: "https://example.com/e"},
  } as unknown as EventDocument), (error) => error instanceof HttpsError &&
    error.code === "failed-precondition");
});
