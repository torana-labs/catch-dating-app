"use strict";

module.exports = {newId, get ORGANIZER() {
  return idFor("organizerId");
}, get EVENT() {
  return idFor("eventId");
}, HASH: "a".repeat(64)};

const {idFor} = require("../world.cjs");

let made = 0;
/** A request id nothing has used. */
function newId(what) {
  made += 1;
  return `story-${what}-${String(made).padStart(4, "0")}`;
}
