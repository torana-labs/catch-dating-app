"use strict";

// Compares what a sweep found with what has been reviewed (reviewed.json) and
// says, in plain words, what is new. Empty means nothing is.

module.exports = {admits, allowed, outsiders, verdict};

const EVERYONE = ["nobody", "stranger", "guest", "host", "owner", "staff"];
const SIGNED_IN = EVERYONE.slice(1);
const KNOWN = EVERYONE.slice(2);
const TEAM = ["host", "owner"];

// Who each policy (functions/src/platform/callables/policies.ts) lets in. The
// practice world's owner is also a sales partner.
const ADMITS = {
  public: EVERYONE, linkHolder: EVERYONE,
  signedIn: SIGNED_IN, eligibleGuests: SIGNED_IN, confirmed: KNOWN, custom: KNOWN,
  recordOwner: KNOWN, eitherSide: KNOWN, eventGuests: KNOWN, eventGuestsAndTeam: KNOWN, demoGuests: KNOWN,
  organizerManager: TEAM, organizerManagers: TEAM, eventManagers: TEAM, eventTeam: TEAM, programManagers: TEAM,
  programTeam: TEAM, momentTeam: TEAM, rehearsalHost: TEAM, organizerOwner: ["owner"],
  adminRoles: ["staff"], adminOwner: ["staff"], salesTeam: ["staff"], salesManagers: ["staff"],
  salesPartners: ["staff", "owner"],
};

/** The people a policy's name says it admits; null for a name not listed. */
function admits(policy) {
  if (/ or linkHolder\(.*\)$/su.test(policy)) return EVERYONE;
  return ADMITS[policy.replace(/(\(|, phone confirmed$).*$/su, "")] ?? null;
}

/** Whether a reviewed entry covers this fault of this Function. */
function allowed(reviewed, name, why) {
  return reviewed.faults.some((entry) => entry.why && why.includes(entry.why) && (!entry.only || entry.only.includes(name)));
}

/** Who a story tries in the right person's place: whom the policy, or a reviewed reason, doesn't let in. */
function outsiders({name, policy}, reviewed) {
  const invited = (policy ? admits(policy) : KNOWN) ?? [];
  return [["nobody", "nobody", "signedOut"], ["passerby", "stranger", "strangers"]]
    .filter(([, like, list]) => !invited.includes(like) && !(name in reviewed[list])).map(([person]) => person);
}

/** Everyone who got in although the Function's policy doesn't admit them. */
function uninvited({name, policy, reached}, reviewed) {
  const invited = policy ? admits(policy) : KNOWN;
  if (!invited) return [`${name} has the policy "${policy}", which ADMITS in verdict.cjs doesn't know: say there who it lets in`];
  const lists = {stranger: "strangers", nobody: "signedOut"};
  return EVERYONE.flatMap((person) => {
    const excused = lists[person] && name in reviewed[lists[person]];
    if (invited.includes(person)) {
      return excused ? [`${name} is open to them by its policy: take it out of "${lists[person]}"`] : [];
    }
    if (excused || !["ok", "outside"].includes(reached[person].kind)) return [];
    const who = person === "nobody" ? "someone who is not signed in" : `the ${person}`;
    return [`${name} lets in ${who}, but its policy is ${policy ?? "not declared"}. Fix the check or the policy` +
      `${lists[person] ? `, or say under "${lists[person]}" why it is right` : ""}`];
  });
}

function verdict(rows, reviewed) {
  const news = [];
  for (const row of rows) {
    for (const {person, label, why, where} of row.broken) {
      if (!allowed(reviewed, row.name, why)) {
        news.push(`${row.name} breaks for ${person}, ${label}: ${why}${where ? ` (${where})` : ""}`);
      }
    }
    const reaches = Object.values(row.reached).some(({kind}) => kind === "ok" || kind === "outside");
    if (!reaches && !(row.name in reviewed.unreached) && !reviewed.inStories.includes(row.name)) {
      news.push(`${row.name} never got past a refusal: ${row.reached[row.best].why}. Find a way in with ` +
        `functions/test/sweep/explore.cjs --only=${row.name}, tell a story that gets there (stories/), or add it to "unreached" with the reason`);
    }
    if (reaches && row.name in reviewed.unreached) news.push(`${row.name} is reached now: take it out of "unreached"`);
    news.push(...uninvited(row, reviewed));
  }
  return news;
}
