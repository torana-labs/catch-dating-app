import assert from "node:assert/strict";
import test from "node:test";
import {getPathMatch} from "next/dist/shared/lib/router/utils/path-match.js";
import config from "../../next.config.mjs";

// The app claims only /app/booking/... (#2955). Without the app, that link
// must land on the website's booking page and keep its ?payment= query.
test("an app payment return link opens the website booking page", async () => {
  const redirects = await config.redirects();
  const redirect = redirects.find(entry => entry.source.startsWith("/app/booking"));
  assert.deepEqual(redirect, {source: "/app/booking/:eventId", destination: "/booking/:eventId", permanent: false});
  // Next passes the query through unless the redirect drops it.
  assert.equal(redirect.has, undefined);
  assert.equal(redirect.missing, undefined);
  assert(!redirect.destination.includes("?"));
  const match = getPathMatch(redirect.source);
  assert.deepEqual(match("/app/booking/event-1"), {eventId: "event-1"});
  assert.deepEqual(match("/app/booking/event-1/"), {eventId: "event-1"});
  assert.equal(match("/app/booking"), false);
  assert.equal(match("/booking/event-1"), false);
  assert.equal(match("/app/booking/event-1/extra"), false);
});
