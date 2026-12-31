import path from "node:path";
import {fileURLToPath} from "node:url";
import {spawnSync} from "node:child_process";
import {existsSync, readFileSync} from "node:fs";
const root = path.dirname(fileURLToPath(import.meta.url));
const browserKeys = [
  "VITE_FIREBASE_API_KEY", "VITE_FIREBASE_AUTH_DOMAIN", "VITE_FIREBASE_PROJECT_ID",
  "VITE_FIREBASE_STORAGE_BUCKET", "VITE_FIREBASE_MESSAGING_SENDER_ID", "VITE_FIREBASE_APP_ID",
  "VITE_FIREBASE_MEASUREMENT_ID", "VITE_WEBSITE_APPCHECK_SITE_KEY",
  "VITE_CONSUMER_APP_URL",
];
/** The copies tool/marketing/size_website_pictures.mjs made before this build, or none: pages then load each picture as it is. */
function sizedPictures() {
  const record = path.join(root, "public/assets/sized/sizes.json");
  if (!existsSync(record)) return undefined;
  const {version, widths} = JSON.parse(readFileSync(record, "utf8"));
  return {version, widths};
}
export default {
  // Bind production eligibility to the browser configuration of this build.
  // A runtime stage switch cannot turn an unconfigured preview into production.
  env: {CATCH_NEXT_PRODUCTION_BUILD_READY: String(spawnSync(process.execPath,
    [path.join(root, "../tool/env/check_web_hosting_env.mjs"), "marketing", "--expected-project-id", "catch-dating-app-64e51"],
    {env: process.env, stdio: "ignore"}).status === 0)},
  output: "standalone",
  outputFileTracingRoot: path.resolve(root, ".."),
  poweredByHeader: false,
  async headers() {
    return [
      {source: "/.well-known/apple-app-site-association", headers: [{key: "Content-Type", value: "application/json"}]},
      // A copy's address changes with its bytes (?v=), so browsers and the CDN may keep it.
      {source: "/assets/sized/:path*", headers: [{key: "Cache-Control", value: "public, max-age=2592000, s-maxage=2592000"}]},
    ];
  },
  // A hosted payment page returns a guest who paid in the app to
  // /app/booking/..., the one address the app claims as a link. Without the
  // app it opens the website's booking page with the same ?payment= query
  // (Next passes the query through). The app's other link, a membership
  // renewal reminder's /app/memberships, is a page of its own instead
  // (features/appMemberships): it is never redirected.
  async redirects() {
    return [{source: "/app/booking/:eventId", destination: "/booking/:eventId", permanent: false}];
  },
  skipTrailingSlashRedirect: true,
  typescript: {tsconfigPath: "tsconfig.next.json"},
  // Public pages wait for authorization and metadata before sending any HTML.
  htmlLimitedBots: /.*/,
  serverExternalPackages: ["firebase-admin", "ajv", "ajv-formats"],
  webpack(config, {webpack}) {
    config.resolve.alias["@content"] = path.join(root, "src/content");
    config.plugins.push(new webpack.NormalModuleReplacementPlugin(/schema_contract_validators\.mjs$/, resource => {
      resource.request = path.join(root, "scripts/next/publicValidators.mjs");
    }));
    config.plugins.push(new webpack.NormalModuleReplacementPlugin(/(?:^|\/)data(?:\.ts)?$/, resource => {
      if (path.resolve(resource.context, resource.request).replace(/\.ts$/, "") ===
          path.join(root, "src/features/organizers/model/data")) {
        resource.request = path.join(root, "src/features/organizers/model/emptyData.ts");
      }
    }));
    // Shared browser configuration may receive import.meta.env as one object.
    // Construct that object only from public keys; never serialize process.env.
    const browserEnvironment = Object.fromEntries(browserKeys.map(key => [key, process.env[key] ?? ""]));
    config.plugins.push(new webpack.DefinePlugin({
      "import.meta.env.SIZED_PICTURES": JSON.stringify(sizedPictures()) ?? "undefined",
      "import.meta.env": JSON.stringify({...browserEnvironment, DEV: false, MODE: "production"}),
    }));
    return config;
  },
};
