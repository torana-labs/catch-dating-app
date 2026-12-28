"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const {after, before, test} = require("node:test");
const {ESLint} = require("eslint");
const parser = require("@typescript-eslint/parser");
const rule = require("./no-direct-message-send.cjs");

let root;

const providers = {
  "src/platform/delivery/organizerWhatsappProvider.ts": `export class MetaWhatsappProvider {
    async sendTemplate(to: string) { return to; }
    async listTemplates() { return []; }
  }`,
  "src/platform/email/emailProvider.ts":
    "export interface TransactionalEmail {to: string}\n" +
    "export interface TransactionalEmailProvider {submit(mail: TransactionalEmail): Promise<string>}",
  "src/platform/push/notifications.ts": "export const buildFcmMessage = (push: string) => push;",
  "node_modules/firebase-admin/lib/messaging/index.d.ts":
    "export declare class Messaging {send(push: string): Promise<string>}\n" +
    "export declare function getMessaging(): Messaging;",
};

/** One planted file per way of sending without the module. */
const planted = {
  call: `import {MetaWhatsappProvider} from "../platform/delivery/organizerWhatsappProvider";
    export const go = () => new MetaWhatsappProvider().sendTemplate("a");`,
  narrowed: `import type {MetaWhatsappProvider} from "../platform/delivery/organizerWhatsappProvider";
    type Sender = Pick<MetaWhatsappProvider, "sendTemplate">;
    export const go = (anything: () => Sender) => anything().sendTemplate("a");`,
  optional: `import type {TransactionalEmailProvider} from "../platform/email/emailProvider";
    export const go = (mailer?: TransactionalEmailProvider) => mailer?.submit({to: "a"});`,
  borrowed: `import type {TransactionalEmailProvider} from "../platform/email/emailProvider";
    export const go = (mailer: TransactionalEmailProvider) => { const {submit} = mailer; return submit({to: "a"}); };`,
  retyped: `import type {TransactionalEmail} from "../platform/email/emailProvider";
    export const go = (mailer: {submit(mail: TransactionalEmail): unknown}) => mailer.submit({to: "a"});`,
  push: `import {getMessaging} from "../../node_modules/firebase-admin/lib/messaging/index";
    export const go = () => getMessaging().send("a");`,
  encoded: `import {buildFcmMessage} from "../platform/push/notifications";
    export const go = () => buildFcmMessage("a");`,
  address: "export const go = () => fetch(\"https://api.resend.com/emails\");",
  built: "export const go = (host: string) => fetch(`https://fcm.googleapis.com/v1/${host}`);",
};

const innocent = {
  form: "export const go = (form: {submit(value: string): void}) => form.submit(\"a\");",
  response: "export const go = (res: {send(body: string): void}) => res.send(\"ok\");",
  templates: `import {MetaWhatsappProvider} from "../platform/delivery/organizerWhatsappProvider";
    export const go = () => new MetaWhatsappProvider().listTemplates();`,
};

const files = (sources) => Object.fromEntries(
  Object.entries(sources).map(([name, text]) => [`src/domain/${name}.ts`, text]));

before(() => {
  root = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), "message-send-rule-")));
  const all = {...providers, ...files(planted), ...files(innocent),
    "src/platform/messaging/door.ts": planted.call.replace("../platform/", "../"),
    "tsconfig.json": JSON.stringify({compilerOptions: {strict: true, noEmit: true,
      module: "commonjs", target: "es2022", lib: ["es2022", "dom"], types: []}, include: ["src"]})};
  for (const [name, text] of Object.entries(all)) {
    fs.mkdirSync(path.dirname(path.join(root, name)), {recursive: true});
    fs.writeFileSync(path.join(root, name), text);
  }
});
after(() => fs.rmSync(root, {recursive: true, force: true}));

async function lint(pattern, waiting = {}) {
  const eslint = new ESLint({cwd: root, overrideConfigFile: true, overrideConfig: [{
    files: ["src/**/*.ts"],
    languageOptions: {parser, parserOptions: {project: ["tsconfig.json"], tsconfigRootDir: root,
      // On CI the parser expects to read each file once; these tests read some twice.
      disallowAutomaticSingleRunInference: true}},
    plugins: {catch: {rules: {"no-direct-message-send": rule}}},
    rules: {"catch/no-direct-message-send": ["error", waiting]},
  }]});
  const results = await eslint.lintFiles(pattern);
  return Object.fromEntries(results.map(({filePath, messages}) =>
    [path.basename(filePath, ".ts"), messages.map(({messageId, message}) => messageId ?? message)]));
}

test("every way of sending without the module fails", async () => {
  assert.deepEqual(await lint(Object.keys(files(planted))),
    Object.fromEntries(Object.keys(planted).map((name) => [name, ["direct"]])));
});

test("the module itself, and methods that only share a name, pass", async () => {
  assert.deepEqual(await lint([...Object.keys(files(innocent)), "src/platform/messaging/door.ts"]),
    {...Object.fromEntries(Object.keys(innocent).map((name) => [name, []])), door: []});
});

test("a waiting file passes until it stops sending, then must leave the list", async () => {
  const waiting = {"src/domain/call.ts": "Held.", "src/domain/form.ts": "Held."};
  assert.deepEqual(await lint(Object.keys(waiting), waiting), {call: [], form: ["settled"]});
});
