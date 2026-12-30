"use strict";

// Loaded ahead of a server that must not leave this machine: whatever it asks
// of anyone else fails as if there were no network.

const inside = globalThis.fetch;
globalThis.fetch = (input, init) => {
  const {hostname} = new URL(typeof input === "string" ? input : input.url ?? String(input));
  return hostname === "127.0.0.1" || hostname === "localhost" ? inside(input, init) :
    Promise.reject(new TypeError(`fetch failed: ${hostname} is outside the practice world`));
};
