import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {File, Storage} from "@google-cloud/storage";
import * as admin from "firebase-admin";
import {privateFileLink, privateUploadForm} from "./privateFileLink";

const FUNCTIONS = path.resolve(__dirname, "../../..");
const file = () => new Storage({projectId: "demo-catch"}).bucket("sample")
  .file("private/answers.csv");

function signer() {
  const asked: string[] = [];
  return {asked, signAs: async (email: string) => {
    asked.push(email);
    return Buffer.from("signature").toString("base64");
  }};
}

test("a read link is signed by the account that only reads", async () => {
  process.env.GCLOUD_PROJECT = "demo-catch";
  const {asked, signAs} = signer();
  const url = new URL(await privateFileLink(file(), 1_900_000_000_000, signAs));
  const reader = "catch-form-review@demo-catch.iam.gserviceaccount.com";
  assert.deepEqual(asked, [reader]);
  assert.equal(url.pathname, "/sample/private/answers.csv");
  assert.equal(url.searchParams.get("GoogleAccessId"), reader);
  assert.equal(url.searchParams.get("Expires"), "1900000000");
});

test("an upload form is signed by the account that only adds", async () => {
  process.env.GCLOUD_PROJECT = "demo-catch";
  const {asked, signAs} = signer();
  const form = await privateUploadForm(file(),
    {expires: Date.now() + 60_000}, signAs);
  const adder = "catch-form-upload@demo-catch.iam.gserviceaccount.com";
  assert.deepEqual(asked, [adder]);
  assert.equal(form.fields.key, "private/answers.csv");
  assert.match(form.fields["x-goog-credential"], new RegExp(`^${adder}/`, "u"));
});

test("the Admin SDK's files are the kind signed here", () => {
  // A second copy of the storage package would skip the signing account.
  const app = admin.initializeApp({projectId: "demo-catch",
    storageBucket: "sample"}, "privateFileLink");
  assert.ok(app.storage().bucket().file("private/a.csv") instanceof File);
});

test("every private link is made here", () => {
  // createOrganizerFormAssetIntent runs as the upload account itself.
  const allowed = ["domain/forms/organizerFormResponses.ts",
    "platform/links/privateFileLink.ts"];
  const root = path.join(FUNCTIONS, "src");
  const makers = fs.readdirSync(root, {recursive: true, encoding: "utf8"})
    .filter((name) => name.endsWith(".ts") && !/test|fixture/iu.test(name))
    .filter((name) => /\.(?:getSignedUrl|generateSignedPostPolicyV\d)\(/u
      .test(fs.readFileSync(path.join(root, name), "utf8")));
  assert.deepEqual(makers.sort(), allowed);
});
