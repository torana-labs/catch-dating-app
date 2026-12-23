import assert from "node:assert/strict";
import test from "node:test";
import {getPathMatch} from "next/dist/shared/lib/router/utils/path-match.js";
import config from "../../next.config.mjs";

// A membership renewal reminder links /app/memberships?m=<id> (#2717). The app
// claims it; without the app it is the website's own open-the-app page, so no
// redirect may take it, its ?m= query included, anywhere else (the homepage
// would lose a member reading the email on a laptop).
test("an app memberships link is not redirected", async () => {
  const redirects = await config.redirects();
  for (const path of ["/app/memberships", "/app/memberships/"]) {
    const taken = redirects.filter(entry => getPathMatch(entry.source)(path) !== false);
    assert.deepEqual(taken, [], path);
  }
  // The payment return redirect stays, and stays on /app/booking alone.
  assert(redirects.some(entry => entry.source === "/app/booking/:eventId"));
});
