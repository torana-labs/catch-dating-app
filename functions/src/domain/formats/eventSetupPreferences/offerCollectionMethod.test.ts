import assert from "node:assert/strict";
import test from "node:test";
import {collectionMethodForMode, offerCollectionMethod} from
  "./offerCollectionMethod";

test("every collection mode maps to its collection method", () => {
  assert.equal(collectionMethodForMode("catchCheckout"), "providerCheckout");
  assert.equal(collectionMethodForMode("reusablePage"), "paymentLink");
  assert.equal(collectionMethodForMode("personalRequest"), "paymentLink");
  assert.equal(collectionMethodForMode("manualInstructions"),
    "localTransfer");
});

test("a null or unknown collection mode has no method", () => {
  assert.equal(collectionMethodForMode(null), null);
  assert.equal(collectionMethodForMode(undefined), null);
  assert.equal(collectionMethodForMode("cash"), null);
  assert.equal(collectionMethodForMode("wireTransfer"), null);
});

test("an offer without a stored method falls back to its mode", () => {
  assert.equal(offerCollectionMethod({collectionMode: "catchCheckout"}),
    "providerCheckout");
  assert.equal(offerCollectionMethod({collectionMode: null}), null);
  assert.equal(offerCollectionMethod(null), null);
  assert.equal(offerCollectionMethod(undefined), null);
});

test("a stored collection method wins over the collection mode", () => {
  assert.equal(offerCollectionMethod({collectionMode: "catchCheckout",
    collectionMethod: "localTransfer"}), "localTransfer");
  assert.equal(offerCollectionMethod({collectionMode: "reusablePage",
    collectionMethod: "providerCheckout"}), "providerCheckout");
});

test("an invalid stored collection method falls back to the mode", () => {
  assert.equal(offerCollectionMethod({collectionMode: "catchCheckout",
    collectionMethod: "cash"}), "providerCheckout");
  assert.equal(offerCollectionMethod({collectionMode: "manualInstructions",
    collectionMethod: null}), "localTransfer");
});
