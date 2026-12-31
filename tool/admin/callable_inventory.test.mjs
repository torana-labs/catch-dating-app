import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
import {adminCallableNames, readAdminCallableSources} from "./callable_inventory.mjs";

test("catalog and validator discovery cover central and feature-owned APIs", () => {
  assert.deepEqual(adminCallableNames(`
    httpsCallable<Request, Response>(functions, "adminLegacy")(payload);
    call("adminSalesRead", {organizerId});
    call<Request, Response>("adminSalesWrite", payload);
    call("adminSalesRead", input);
    const unrelated = "adminNotInvoked";
  `), ["adminLegacy", "adminSalesRead", "adminSalesWrite"]);
});

test("a call with an inline type in its generics is still found", () => {
  assert.deepEqual(adminCallableNames(`
    const page = await call<{status: string; limit: number}, {rows: Array<{intentId: string; revision: number}>}>(
      "adminListWithInlineTypes", {status: "open", limit: 50});
    invokeAdminCallable<{id: string; revision: number}, void>("manageWithInlineTypes", payload);
  `), ["adminListWithInlineTypes", "manageWithInlineTypes"]);
});

test("the validated boundary also covers callables without the admin prefix", () => {
  assert.deepEqual(adminCallableNames(`
    function invokeAdminCallable<RequestData, ResponseData>(name: string, payload: RequestData) {}
    invokeAdminCallable<Request, Response>("manageCommercialTerms", payload);
    invokeAdminCallable("managePaymentRoutingPolicy", payload);
    httpsCallable(functions, "getOrganizerEntitlement");
    call("proposeSalesPartnerDemoWording", payload);
  `), ["manageCommercialTerms", "managePaymentRoutingPolicy"]);
});

test("a name held in a constant is found when the constant is what gets called", () => {
  assert.deepEqual(adminCallableNames(`
    const name = "adminHeldInAConstant";
    const other = "adminNotInvoked";
    httpsCallable<typeof payload, Response>(functions, name)(payload);
  `), ["adminHeldInAConstant"]);
});

test("no command named in Admin's own calls is missed", () => {
  // A missed command has no generated check, so its screen stops with
  // "validator is not generated" before it reaches the backend.
  const root = fileURLToPath(new URL("../..", import.meta.url));
  const actions = path.join(root, "contracts/admin/actions");
  const commands = new Set(fs.readdirSync(actions).flatMap(file =>
    [...fs.readFileSync(path.join(actions, file), "utf8").matchAll(/"callable": "([^"]+)"/gu)].map(match => match[1])));
  const source = readAdminCallableSources(root);
  const found = new Set(adminCallableNames(source));
  const named = [...source.matchAll(/["']([a-z][A-Za-z0-9]+)["']/gu)].map(match => match[1]);
  assert.deepEqual([...new Set(named)].filter(name => commands.has(name) && !found.has(name)), []);
});

test("the files are found however Admin imports its caller", () => {
  // Every name lost here is an answer Admin stops checking, without a word.
  const names = adminCallableNames(readAdminCallableSources(fileURLToPath(new URL("../..", import.meta.url))));
  assert.ok(names.length > 150, `only ${names.length} calls were found in Admin`);
});
