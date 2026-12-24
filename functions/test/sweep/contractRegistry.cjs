"use strict";

// Every generated contract by title, with its references already inlined.
const path = require("node:path");

let byTitle;
function schemas() {
  if (!byTitle) {
    const registry = require(path.resolve(__dirname, "../../../tool/contracts/generated/schema_contract_registry.mjs"));
    byTitle = new Map(Object.values(registry).filter((schema) => schema?.title).map((schema) => [schema.title, schema]));
  }
  return byTitle;
}

module.exports = {schemas};
