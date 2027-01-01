import assert from "node:assert/strict";
import test from "node:test";
import {hostLeadAttribution} from "./leadAttribution";

const touch = {capturedAt: "2026-12-01T10:00:00.000Z",
  landingPath: "/run-clubs/", landingUrl: "https://catch.example/run-clubs/",
  referrer: "https://search.example/?q=private",
  values: {utm_source: "google", utm_campaign: "Launch week!",
    utm_term: "words typed", gclid: "synthetic-click"}};
const consent = {analytics: true, updatedAt: "2026-12-01T10:00:01.000Z"};

test("keeps reviewed labels and the landing page, and nothing else", () => {
  const kept = {capturedAt: touch.capturedAt, landingPath: "/run-clubs/",
    values: {utm_source: "google"}};
  assert.deepEqual(hostLeadAttribution({firstTouch: touch, lastTouch: touch},
    consent), {consentedAt: consent.updatedAt, firstTouch: kept,
    lastTouch: kept});
});

test("keeps nothing without the visitor's analytics choice", () => {
  const both = {firstTouch: touch, lastTouch: touch};
  assert.equal(hostLeadAttribution(both, {...consent, analytics: false}),
    null);
  assert.equal(hostLeadAttribution(both, null), null);
  assert.equal(hostLeadAttribution(null, consent), null);
  assert.equal(hostLeadAttribution({firstTouch: touch,
    lastTouch: {...touch, landingPath: "/f/form?token=1"}}, consent), null);
});
