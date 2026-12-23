// The request schema of outreach.propose, for its validator, the OpenAPI
// document and the MCP tool. It imports nothing, so openapi.ts can read it.

const id = {type: "string", minLength: 1, maxLength: 96,
  pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$"};
const words = (maxLength: number) =>
  ({type: "string", minLength: 1, maxLength});
const dateTime = {type: "string", format: "date-time"};
const strict = (required: string[], properties: Record<string, unknown>) =>
  ({type: "object", additionalProperties: false, required, properties});

const evidence = strict(["claimKey", "sourceType", "sourceRef", "observedAt",
  "confidence"], {
  claimKey: {enum: ["identity", "recurrence", "operation", "stack", "other"]},
  signalId: {...id, description: "What the evidence shows. " +
    "evidenceRules in outreach.status lists the ones that count."},
  sourceType: {enum: ["first_party", "public_web"]},
  sourceRef: {...words(320), description: "The public page you saw it on."},
  observedAt: {...dateTime, description: "When you saw it, in UTC."},
  validThrough: dateTime,
  confidence: {enum: ["high", "medium", "low"]},
  normalizedValue: words(500),
  excerpt: {...words(500), description: "What the page says, in short."},
  basis: {enum: ["observed", "inferred"]},
});

export const OUTREACH_PROPOSAL_SCHEMA: Record<string, unknown> = strict(
  ["organizerId", "requestId", "evidence", "message"], {
    organizerId: id,
    requestId: {type: "string", minLength: 8, maxLength: 96,
      pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$"},
    instagram: {...words(200), description: "The organizer's own public " +
      "handle, when the host has none on record or the wrong one."},
    correctsInstagram: {...words(200), description: "Only when the handle " +
      "on record is wrong: the wrong one, exactly as hosts.get shows it. " +
      "The Owner approves the change with the message."},
    person: {...strict([], {
      contactId: id,
      name: words(160),
      role: words(160),
      sourceUrl: {...words(320), description: "The public page that names " +
        "them."},
    }), description: "Who you are writing to. Leave it out to write to the " +
      "organizer's team."},
    evidence: {type: "array", maxItems: 8, items: evidence},
    message: strict(["observation", "evidenceIndexes", "capabilityTemplateId",
      "ctaTemplateId"], {
      observation: {...words(500), description: "Your opening line: " +
        "something true about them that the evidence shows."},
      evidenceIndexes: {type: "array", maxItems: 8, uniqueItems: true,
        items: {type: "integer", minimum: 0, maximum: 7},
        description: "Which items of evidence show it, counted from 0."},
      evidenceIds: {type: "array", maxItems: 8, uniqueItems: true, items: id,
        description: "Accepted evidence that shows it, from " +
          "drafting.catalog."},
      capabilityTemplateId: id,
      ctaTemplateId: id,
    }),
  });
