// Request schemas of the prospecting actions (prospecting.ts), kept apart so
// openapi.ts can read them without an import cycle.

const id = {type: "string", minLength: 1, maxLength: 96,
  pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$"};
// Shorter than other request IDs: the door prefixes each with its client.
const requestId = {type: "string", minLength: 8, maxLength: 80,
  pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$"};
const name = {type: "string", minLength: 2, maxLength: 160};
const strict = (required: string[], properties: Record<string, unknown>) =>
  ({type: "object", additionalProperties: false, required, properties});

const identity = {
  city: {type: "string", minLength: 2, maxLength: 160,
    description: "A city we run in."},
  instagram: {type: "string", minLength: 1, maxLength: 160,
    description: "The organizer's public handle or profile link."},
  website: {type: "string", minLength: 4, maxLength: 160,
    description: "The organizer's own site."},
};

export const PROSPECTING_SCHEMAS: Record<string, Record<string, unknown>> = {
  "hosts.add": strict(["requestId", "name", "city"], {
    requestId, name, ...identity,
    sourceUrl: {type: "string", minLength: 8, maxLength: 500,
      pattern: "^https?://",
      description: "The public page where you found this organizer."},
    summary: {type: "string", minLength: 1, maxLength: 1200},
  }),
  "leads.list": strict([], {
    limit: {type: "integer", minimum: 1, maximum: 50}, cursor: id,
  }),
  "leads.complete": strict(["requestId", "importId", "rowId"], {
    requestId, importId: id,
    rowId: {type: "string", pattern: "^[0-9]{3}$"}, name, ...identity,
  }),
};
