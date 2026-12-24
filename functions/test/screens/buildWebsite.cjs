"use strict";

// Builds the website for functions/test/screens/website.cjs: the same build as
// production, set up for a practice project that exists nowhere.
//
//   node functions/test/screens/buildWebsite.cjs

module.exports = {PROJECT: "demo-catch-website"};

const {execFileSync} = require("node:child_process");
const path = require("node:path");

async function main() {
  const website = path.resolve(__dirname, "../../../website");
  const {developmentFirebaseConfig: config} = await import(path.resolve(website, "../packages/web-config/firebase.ts"));
  const settings = {API_KEY: config.apiKey, AUTH_DOMAIN: config.authDomain, PROJECT_ID: module.exports.PROJECT, STORAGE_BUCKET: config.storageBucket,
    MESSAGING_SENDER_ID: config.messagingSenderId, APP_ID: config.appId};
  execFileSync("npm", ["run", "build:next"], {cwd: website, stdio: "inherit", env: {...process.env, NEXT_TELEMETRY_DISABLED: "1", VITE_WEBSITE_APPCHECK_SITE_KEY: "sample-key",
    ...Object.fromEntries(Object.entries(settings).map(([name, value]) => [`VITE_FIREBASE_${name}`, value]))}});
}

if (require.main === module) {
  main().catch((error) => {
    console.error(error.message);
    process.exit(1);
  });
}
