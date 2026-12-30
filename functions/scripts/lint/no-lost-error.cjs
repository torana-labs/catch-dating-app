"use strict";

// The logger writes its last argument as JSON, and an error in JSON is "{}":
// the log then says that something failed and never why. This rule fails any
// log call that puts a caught error in that object as it is.

/** Names that hold what was caught: error, err, cause, persistError. */
const CAUGHT = /^(?:e|err|error|cause|\w+Error)$/u;

module.exports = {
  meta: {
    type: "problem",
    docs: {description: "Log errorFacts(error), never the error itself."},
    schema: [],
    messages: {
      lost: "An error logged like this comes out as {}. Log errorFacts({{name}}) " +
        "(src/platform/callables/hiddenCause.ts).",
    },
  },
  create(context) {
    return {
      "CallExpression[callee.object.name='logger'] > ObjectExpression > Property"(node) {
        const {value} = node;
        if (value.type === "Identifier" && CAUGHT.test(value.name)) {
          context.report({node, messageId: "lost", data: {name: value.name}});
        }
      },
    };
  },
};
