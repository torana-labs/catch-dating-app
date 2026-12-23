// Request schemas of the drafting actions (drafting.ts), for the OpenAPI
// document and MCP tool inputs. Kept apart from drafting.ts, which imports
// the gateway, so openapi.ts can read them without an import cycle.
import {OUTREACH_PROPOSAL_SCHEMA} from
  "../admin/salesIntelligence/outreachProposalSchema";

const id = {type: "string", minLength: 1, maxLength: 96,
  pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$"};
const ids = (maxItems: number) =>
  ({type: "array", maxItems, uniqueItems: true, items: id});
// Shorter than other request IDs: the door prefixes each with its client.
const requestId = {type: "string", minLength: 8, maxLength: 80,
  pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$"};
const strict = (required: string[], properties: Record<string, unknown>) =>
  ({type: "object", additionalProperties: false, required, properties});

export const DRAFTING_SCHEMAS: Record<string, Record<string, unknown>> = {
  // A shorter requestId, like the others here.
  "outreach.propose": {...OUTREACH_PROPOSAL_SCHEMA, properties: {
    ...OUTREACH_PROPOSAL_SCHEMA.properties as Record<string, unknown>,
    requestId}},
  "drafting.catalog": strict(["organizerId"], {organizerId: id}),
  "drafting.job": strict(["organizerId", "requestId"],
    {organizerId: id, requestId}),
  "drafting.drafts": strict([], {
    organizerId: id,
    status: {enum: ["pending_review", "approved", "rejected"]},
    limit: {type: "integer", minimum: 1, maximum: 50},
  }),
  "drafting.saveClause": strict(["requestId", "clauseId", "organizerId",
    "expectedRevision", "kind", "text", "evidenceIds", "validUntil",
    "permission"], {
    requestId, clauseId: id, organizerId: id,
    expectedRevision: {type: "integer", minimum: 0},
    kind: {enum: ["observation", "capability", "reference", "cta"]},
    text: {type: "string", minLength: 1, maxLength: 500},
    evidenceIds: ids(8),
    validUntil: {type: "string", format: "date-time"},
    permission: {enum: ["not_required", "private_mention", "withdrawn"]},
    templateId: id,
  }),
  "drafting.generate": strict(["requestId", "sourceRequest"], {
    requestId,
    sourceRequest: strict(["organizerId", "contactId", "opportunityId",
      "observationIds", "capabilityIds", "referenceIds", "ctaIds", "channel",
      "purpose"], {
      organizerId: id, contactId: id, opportunityId: id,
      observationIds: ids(12), capabilityIds: ids(12),
      referenceIds: ids(8), ctaIds: ids(8),
      channel: {enum: ["email", "message"]},
      purpose: {enum: ["first_message", "follow_up"]},
      priorActivityId: id,
    }),
  }),
};

