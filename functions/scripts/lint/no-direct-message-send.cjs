"use strict";

// Every message a person gets from us (app, WhatsApp, text, RCS, email) goes
// through src/platform/messaging, which picks the channel and honors the staff
// stop. This rule fails any other file that reaches a provider: by touching
// one of its send methods (found by where TypeScript says the method is
// declared, so a renamed or wrapped variable is still caught), by encoding a
// push, or by naming a provider's address.

const MODULE = "/src/platform/messaging/";

/** Provider file (or package folder) to the methods that send from it. */
const SENDERS = [
  ["/src/platform/delivery/organizerWhatsappProvider.ts", /^send(Template|Text)$/u],
  ["/src/platform/delivery/gupshupSmsTransport.ts", /^submit$/u],
  ["/src/platform/email/emailProvider.ts", /^submit$/u],
  ["/src/platform/email/resendEmailProvider.ts", /^submit$/u],
  ["/src/domain/live/eventSuccess/operations/googleRbmProvider.ts", /^sendText$/u],
  ["/firebase-admin/lib/messaging/", /^send/u],
];

/** The adapters: each names its own provider's address and nothing else does. */
const ADAPTERS = [
  "/src/platform/delivery/gupshupSmsTransport.ts",
  "/src/platform/email/resendEmailProvider.ts",
  "/src/domain/live/eventSuccess/operations/googleRbmProtocol.ts",
];
const ADDRESS = new RegExp("^https://(api\\.resend\\.com|[a-z0-9.-]*smsgupshup\\.com|" +
  "[a-z0-9-]*rcsbusinessmessaging\\.googleapis\\.com|fcm\\.googleapis\\.com)", "u");

const slashes = (file) => file.split("\\").join("/");

module.exports = {
  meta: {
    type: "problem",
    docs: {description: "Send messages only through src/platform/messaging."},
    schema: [{type: "object", additionalProperties: {type: "string", minLength: 1}}],
    messages: {
      direct: "This sends a message without the messaging module. Use sendMessage, or " +
        "openChannel for a sender that records its own attempts (src/platform/messaging).",
      settled: "This file no longer sends directly: take it off the waiting list in eslint.config.cjs.",
    },
  },
  create(context) {
    const file = slashes(context.filename);
    if (file.includes(MODULE)) return {};
    // Files still waiting for another change to land, each with its reason.
    const waiting = Object.keys(context.options[0] ?? {}).some((path) => file.endsWith(`/${path}`));
    const {program, esTreeNodeToTSNodeMap} = context.sourceCode.parserServices;
    const checker = program.getTypeChecker();
    let found = false;
    const report = (node) => {
      found = true;
      if (!waiting) context.report({node, messageId: "direct"});
    };
    const declaredBy = (symbol, name) => (symbol?.declarations ?? []).some((declaration) => {
      const source = slashes(declaration.getSourceFile().fileName);
      return SENDERS.some(([path, methods]) => methods.test(name) && source.includes(path));
    });
    /** Whether reading this member of this object reaches a provider. */
    const sends = (object, name) => {
      if (typeof name !== "string" || !SENDERS.some(([, methods]) => methods.test(name))) return false;
      const at = esTreeNodeToTSNodeMap.get(object);
      const member = checker.getPropertyOfType(checker.getNonNullableType(checker.getTypeAtLocation(at)), name);
      if (!member) return false;
      if (declaredBy(member, name)) return true;
      // A hand-written type for the provider still takes the provider's message.
      return checker.getTypeOfSymbolAtLocation(member, at).getCallSignatures().some((signature) =>
        signature.getParameters().some((parameter) => {
          const type = checker.getTypeOfSymbolAtLocation(parameter, at);
          return declaredBy(type.aliasSymbol ?? type.getSymbol(), name);
        }));
    };
    const address = (node, text) => {
      if (ADDRESS.test(text) && !ADAPTERS.some((path) => file.endsWith(path))) report(node);
    };
    return {
      "MemberExpression"(node) {
        const name = node.computed ? node.property.value : node.property.name;
        if (sends(node.object, name)) report(node);
      },
      // const {sendTemplate} = provider
      "ObjectPattern > Property"(node) {
        if (sends(node.parent, node.key.name ?? node.key.value)) report(node);
      },
      "ImportSpecifier[imported.name='buildFcmMessage']": report,
      "Literal"(node) {
        if (typeof node.value === "string") address(node, node.value);
      },
      "TemplateLiteral"(node) {
        address(node, node.quasis[0].value.raw);
      },
      "Program:exit"(node) {
        if (waiting && !found) context.report({node, messageId: "settled"});
      },
    };
  },
};
