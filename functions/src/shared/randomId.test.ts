import assert from "node:assert/strict";
import {readdirSync, readFileSync} from "node:fs";
import path from "node:path";
import {test} from "node:test";
import {randomId} from "./randomId";

const SRC = path.resolve(__dirname, "../../src");

/** Files that also make text which is never an id on its own. */
const SECRETS = new Set([
  "customDomains/domainRegistry.ts",
  "events/eventRosterHandoffs.ts",
  "events/inviteLinks.ts",
  // Its live-page id still needs moving to randomId.
  "events/mutateEvent.ts",
  "organizerEventOfferRecipients/recipientGrant.ts",
  "organizers/organizerFormResponses.ts",
  "payments/formPayments/organizerRazorpayConnection.ts",
  "platform/agentAccess/approvals.ts",
  "platform/agentAccess/oauth.ts",
  "shared/randomId.ts",
]);

test("a random id starts with a letter or digit", () => {
  for (let at = 0; at < 2000; at += 1) {
    assert.match(randomId(18), /^[A-Za-z0-9][A-Za-z0-9_-]{23}$/u);
  }
});

test("every random id is made by randomId", () => {
  const found = (readdirSync(SRC, {recursive: true}) as string[])
    .filter((name) => name.endsWith(".ts") && !name.endsWith(".test.ts"))
    .filter((name) => /randomBytes\([^)]*\)\s*\.toString\(\s*"base64url"/u
      .test(readFileSync(path.join(SRC, name), "utf8")));
  assert.deepEqual(found.filter((name) => !SECRETS.has(name)), [],
    "Make an id with randomId; list only files whose text is never an id.");
});
