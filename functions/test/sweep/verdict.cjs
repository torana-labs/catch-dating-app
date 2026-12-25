"use strict";

// Compares what a sweep found with what has been reviewed (reviewed.json) and
// says, in plain words, what is new. Empty means nothing is.

module.exports = {allowed, verdict};

/** Whether a reviewed entry covers this fault of this Function. */
function allowed(reviewed, name, why) {
  return reviewed.faults.some((entry) => entry.why && why.includes(entry.why) && (!entry.only || entry.only.includes(name)));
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
    for (const [person, list] of [["stranger", "strangers"], ["nobody", "signedOut"]]) {
      if (row.reached[person].kind === "ok" && !(row.name in reviewed[list])) {
        news.push(`${row.name} answers ${person === "nobody" ? "someone who is not signed in" :
          "a signed-in stranger"}. If that is right, say why under "${list}"`);
      }
    }
  }
  return news;
}
