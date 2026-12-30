import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {defaultNoticeDeps} from "../../domain/payments/money/billNotices";
import {defaultPhoneOf} from "../../domain/payments/money/organizerReferrals";
import {salesLeadDeps} from "../../domain/sales/organizerSync";
import {authAccountOrNull} from "./authAccount";

if (admin.apps.length === 0) admin.initializeApp({projectId: "catch-test"});

test("only a deleted account is no account; Auth not answering is thrown",
  async (t) => {
    let code = "auth/user-not-found";
    t.mock.method(admin.auth(), "getUser", async () => {
      throw Object.assign(new Error("Auth said no"), {code});
    });
    const lookups = [authAccountOrNull, defaultPhoneOf, salesLeadDeps.phoneOf,
      defaultNoticeDeps.verifiedEmail];
    for (const lookup of lookups) assert.equal(await lookup("u1"), null);
    code = "auth/internal-error";
    for (const lookup of lookups) {
      await assert.rejects(lookup("u1"), {code: "auth/internal-error"});
    }
  });
