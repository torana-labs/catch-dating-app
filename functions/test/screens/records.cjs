"use strict";

// The practice world for screens: the sweep's one record of every kind, plus
// one more for every value a status can have, so no list opens empty and every
// badge, tab and filter has something to show.

module.exports = {records};

const {build, failures} = require("../sweep/contractValues.cjs");
const world = require("../sweep/world.cjs");

const STATUSES = ["status", "state", "decision", "stage", "kind", "type", "reviewState", "publicationState", "lifecycle",
  "sourceKind", "category"];
/** Every other record belongs to one of these, or they exist once: one of each. */
const SHARED = /^(?:users|organizers|events|config|publicProfiles|salesIntelligencePolicies|salesDemoCapabilities)$/u;
/** Records kept under their organizer's or person's own id, who must exist. */
const BELONGS = /\/\{(?:organizerId|uid)\}$/u;

/** Fields a contract can't describe fully, but a screen or Function relies on. */
const FACTS = {
  adminInboxItems: (now) => {
    const at = now.toISOString();
    return {waitingSince: at, updatedAt: at, doneAt: null, snoozedUntil: null, nominatorUid: world.PEOPLE.staff,
      recommendation: null, dismissal: null, listingEvent: null};
  },
  externalEvents: () => ({canonicalHostId: world.idFor("organizerId")}),
  // A host someone may write to.
  organizerSalesAccounts: () => ({researchStatus: "qualified", suppressionStatus: "clear"}),
  // A first message follows nothing.
  salesOutreachDrafts: (now, {sourceRequest}) => ({sourceRequest: {...sourceRequest, priorActivityId: null}}),
  // Seven different factors whose weights add up to 100.
  salesIntelligencePolicies: () => ({version: "sample.v1", priorityBands: {high: 70, medium: 40},
    factors: [40, 10, 10, 10, 10, 10, 10].map((weight, at) =>
      ({id: `sample.factor.${at + 1}`, weight, claimKeys: ["identity"], maxAgeDays: 40}))}),
};

function records(options) {
  const {now, optional, timestamp} = options;
  const {built, refused} = world.records(options);
  const placed = new Map();
  const place = ({path, contract, plain}) => {
    Object.assign(plain, FACTS[contract.collection]?.(now, plain));
    const wrong = failures(contract.schema, plain);
    if (wrong.length) refused.push(`${path}: ${wrong[0].instancePath} ${wrong[0].message}`);
    else placed.set(path, {path, contract, plain, data: world.hydrate(plain, timestamp)});
  };

  for (const {path, contract, plain} of built) {
    // A record sits under the id it carries, or the id the code looks it up by.
    const [collection, id, ...rest] = path.split("/");
    const param = /\/\{(\w+)\}$/u.exec(contract.path)?.[1];
    if (rest.length || !param) {
      place({path, contract, plain});
      continue;
    }
    const known = world.bind(param, {type: "string"});
    const carried = typeof plain[param] === "string" && /^[\w.:-]+$/u.test(plain[param]) ? plain[param] : id;
    const next = known && known !== world.idFor(param) ? known : carried;
    if (param in plain) plain[param] = next;
    place({path: `${collection}/${next}`, contract, plain});
  }

  let number = 10;
  const another = (contract, id, given) => {
    let plain;
    try {
      plain = build(contract.schema, {optional, now, bind: (name, schema, at) =>
        at.length === 1 && name in given ? given[name] : world.bind(name, schema, at)});
    } catch {
      return;
    }
    if (contract.idField && typeof plain[contract.idField] === "string") {
      const kept = plain[contract.idField];
      plain[contract.idField] = id;
      if (failures(contract.schema, plain).length) plain[contract.idField] = kept;
    }
    world.applyFacts(contract, plain, now, Object.keys(given));
    if (!failures(contract.schema, plain).length) place({path: `${contract.collection}/${id}`, contract, plain});
  };
  for (const {path, contract, plain} of [...placed.values()]) {
    const [collection, id, ...rest] = path.split("/");
    if (rest.length || SHARED.test(collection) || BELONGS.test(contract.path)) continue;
    for (const key of STATUSES) {
      const values = contract.schema.properties?.[key]?.enum;
      if (!values || values.length < 2 || typeof values[0] !== "string") continue;
      for (const value of values.slice(0, 12)) {
        if (value === plain[key]) continue;
        number += 1;
        another(contract, `${id.slice(0, -String(number).length)}${number}`, {[key]: value});
      }
    }
  }

  const contractOf = (collection) => world.recordContracts().find((contract) => contract.collection === collection);
  // The world leaves out suspensions; here someone else has one of each.
  const actions = contractOf("accountSafetyActions");
  const [kind, {enum: kinds}] = Object.entries(actions.schema.properties).find(([, part]) => part.enum?.length > 2);
  for (const value of kinds) {
    number += 1;
    another(actions, `safetyAction000000${number}`, {[kind]: value, targetUid: "suspendedPerson00001"});
  }
  // The dashboard links each claim to the inbox item it is decided from.
  for (const path of [...placed.keys()]) {
    const [collection, id] = path.split("/");
    if (collection === "organizerClaimRequests") {
      another(contractOf("adminInboxItems"), `claim-${id}`, {type: "claim", sourceKind: "organizerClaimRequest", sourceId: id, sourcePath: path});
    }
  }
  return {built: [...placed.values()], refused};
}
