"use strict";

// Whose call reached for the outside world. Google's clients retry in the
// background, after the call that started them has its answer. Counted by time,
// such a retry would be blamed on whoever calls next; counted by call, it isn't.

const {AsyncLocalStorage} = require("node:async_hooks");

const SECRETS = "secretmanager.googleapis.com";
const REFUSAL = "The sweep does not let calls leave this machine";
const current = new AsyncLocalStorage();
/**
 * Forgets the machine's proxy. A client that uses one connects to it, often on
 * this machine, and the call would leave through a door the guard lets open.
 */
function forgetProxy(env = process.env) {
  for (const name of Object.keys(env)) {
    if (/^(?:npm_config_)?(?:https?|all)_proxy$|^npm_config_proxy$|^NODE_USE_ENV_PROXY$/iu.test(name)) delete env[name];
  }
}

/**
 * Services that do answer, for as long as a story has them open. A web service
 * gets what `fetch` got; Secret Manager gets the method's name and its request.
 */
const standIns = new Map();

/** Has a service answer with what [answer] returns for each request. */
function answerFor(host, answer) {
  standIns.set(host, host === SECRETS ? async (call, request) => await answer({call, request}) :
    async (input, init) => Response.json(await answer({url: String(input.url ?? input), body: JSON.parse(init?.body ?? "null")})));
}

/** Asks an open stand-in. When its answer gets lost, it has still done what it was asked. */
async function askStandIn(host, ...request) {
  const answer = await standIns.get(host)(...request);
  aboutToAnswer(host);
  return answer;
}

class OutsideWorldError extends Error {
  constructor(host) {
    super(`${REFUSAL} (${host}).`);
    this.code = "SWEEP_OUTSIDE_WORLD";
  }
}

let cut = null;

/** Loses one answer: the one after `skip` others. Returns what was lost, once it is. */
function loseAnswer(skip) {
  cut = {left: skip, host: null, answered: 0};
  return cut;
}

/** From now on every answer arrives. */
function keepAnswers() {
  cut = null;
}

/** A stand-in is about to answer. Counted, and once lost, as if the service had gone down just then. */
function aboutToAnswer(host) {
  if (!cut || cut.host || !current.getStore()) return;
  if (cut.left > 0) {
    cut.left -= 1;
    cut.answered += 1;
    return;
  }
  cut.host = host;
  noteOutside(host);
  throw new OutsideWorldError(host);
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

module.exports = {OutsideWorldError, SECRETS, aboutToAnswer, answerFor, askStandIn, followCall, forgetProxy, keepAnswers, loseAnswer, noteOutside, refusedHost, standIns};
