"use strict";

const {test} = require("node:test");
const {RuleTester} = require("eslint");
const rule = require("./no-lost-error.cjs");

RuleTester.describe = (_, run) => run();
RuleTester.it = test;

new RuleTester({languageOptions: {ecmaVersion: 2022, sourceType: "module"}}).run("no-lost-error", rule, {
  valid: [
    "logger.error('It failed.', {id, error: errorFacts(error)});",
    "logger.error('It failed.', {error: error.message});",
    "logger.info('Done.', {errors});",
    "logger.error('It failed.', error);",
    "report({error});",
  ],
  invalid: [
    {code: "logger.error('It failed.', {id, error});", errors: [{messageId: "lost"}]},
    {code: "logger.warn('It failed.', {cause: err});", errors: [{messageId: "lost"}]},
    {code: "logger.warn('It failed.', {programId, persistError});", errors: [{messageId: "lost"}]},
  ],
});
