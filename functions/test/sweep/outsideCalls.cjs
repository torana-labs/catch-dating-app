"use strict";

// Whose call reached for the outside world. Google's clients retry in the
// background, after the call that started them has its answer. Counted by time,
// such a retry would be blamed on whoever calls next; counted by call, it isn't.

const {AsyncLocalStorage} = require("node:async_hooks");

const REFUSAL = "The sweep does not let calls leave this machine";
const current = new AsyncLocalStorage();
/** Services that do answer, for as long as a story has them open (`providers.cjs`). */
const standIns = new Map();

class OutsideWorldError extends Error {
  constructor(host) {
    super(`${REFUSAL} (${host}).`);
    this.code = "SWEEP_OUTSIDE_WORLD";
  }
}

/** Runs one call; `outside` holds the hosts it reached for before it ended. */
async function followCall(work) {
  const own = {outside: [], over: false};
  try {
    return {answer: await current.run(own, work), outside: own.outside};
  } finally {
    own.over = true;
  }
}

/** Notes an attempt for the call that made it; a late one belongs to nobody. */
function noteOutside(host) {
  const own = current.getStore();
  if (own && !own.over) own.outside.push(host);
}

/** The host an error says was refused, for a client two calls share. */
function refusedHost(error) {
  return `${error?.message ?? ""} ${error?.cause?.message ?? ""}`.match(/does not let calls leave this machine \((.*?)\)/u)?.[1] ?? null;
}

module.exports = {OutsideWorldError, followCall, noteOutside, refusedHost, standIns};
