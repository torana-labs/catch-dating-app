import {execFileSync} from "node:child_process";
import {fileURLToPath} from "node:url";

const functions = fileURLToPath(new URL("../../../functions/", import.meta.url));
const backfill = `${functions}scripts/backfill-public-pages.cjs`;
/** Runs in functions/, with its own firebase-admin, as a deployed page write rebuilds the cities. */
const rebuildCities = `
  const {initializeApp} = require("firebase-admin/app");
  const {getFirestore} = require("firebase-admin/firestore");
  initializeApp({projectId: process.argv[1]});
  require("./lib/surfaces/website/cityPlans/rebuild.js").rebuildCities(getFirestore()).then(({failed}) => {
    if (failed.length) throw new Error("City rebuild failed: " + failed.join(", "));
  });`;

/**
 * The website reads only the public page read models, which Functions
 * triggers rebuild in a deployed project. The acceptance runs have no
 * triggers, so after changing an organizer's sources they rebuild its pages,
 * and then every city's plans and organizer directory, with the same rebuild (build Functions first: npm --prefix functions run
 * build). Bound to the isolated emulator; never a live project.
 */
export function rebuildPublicPages(projectId, organizerId) {
  if (process.env.FIRESTORE_EMULATOR_HOST !== "127.0.0.1:8765") throw new Error("Isolated emulator required");
  execFileSync(process.execPath, [backfill, "--project", projectId, "--apply", "--organizer", organizerId],
    {stdio: ["ignore", "ignore", "inherit"], env: process.env});
  execFileSync(process.execPath, ["-e", rebuildCities, projectId],
    {cwd: functions, stdio: ["ignore", "ignore", "inherit"], env: process.env});
}
