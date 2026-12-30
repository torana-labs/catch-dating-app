// Request schemas of the Sales demo actions (demos.ts), for the OpenAPI
// document and MCP tool inputs. Each part repeats its contract
// (contracts/firestore/sales_demo_blueprints.schema.json and
// contracts/shared/sales_demo_setup_plan.schema.json) with references
// inlined; mcp.test.ts checks they still match.

const id = {type: "string", pattern: "^[A-Za-z0-9_-]{3,128}$"};
const text = {type: "string", minLength: 1, maxLength: 160};
const max = (maxLength: number) => ({type: "string", maxLength});
const disposition = {enum: ["exact", "manual", "retained", "unsupported"]};
// The door prefixes each request ID with its client.
const requestId = {type: "string", minLength: 8, maxLength: 80,
  pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$"};
const strict = (required: string[], properties: Record<string, unknown>) =>
  ({type: "object", additionalProperties: false, required, properties});
const requirements = {type: "array", maxItems: 12,
  items: {type: "string", minLength: 1, maxLength: 160}};

export const DEMO_PREVIEW_SCHEMA = strict(["brandName", "headline",
  "scenario", "steps", "retainedTools", "limitations", "cta"], {
  brandName: text, headline: text, scenario: text,
  steps: {type: "array", minItems: 3, maxItems: 3, items: text},
  retainedTools: {type: "array", maxItems: 8, items: text},
  limitations: {type: "array", minItems: 1, maxItems: 8, items: text},
  cta: text,
});
export const DEMO_REVIEW_SCHEMA = strict(["questionTypes", "branching",
  "requiredFields", "scoringApproval", "uploads"], {
  questionTypes: disposition, branching: disposition,
  requiredFields: disposition, scoringApproval: disposition,
  uploads: disposition,
});
export const DEMO_MAPPINGS_SCHEMA = {type: "array", maxItems: 30,
  items: strict(["sourceField", "catchField", "disposition"], {
    sourceField: text, catchField: {anyOf: [text, {type: "null"}]},
    disposition,
  })};
export const DEMO_READ_FORM_SCHEMA = {
  description: "The organizer's own form as a reader saw it, in the Forms " +
    "AI reader's answer shape (functions/src/domain/forms/formImport/aiForm.ts).",
  ...strict(["title", "description", "conditional", "sections"], {
    title: max(160), description: max(2000), conditional: {type: "boolean"},
    sections: {type: "array", minItems: 1, maxItems: 20,
      items: strict(["title", "questions"], {title: max(160),
        questions: {type: "array", maxItems: 120,
          items: strict(["label", "helpText", "kind", "required", "options"], {
            label: {type: "string", minLength: 1, maxLength: 300},
            helpText: max(1000),
            kind: {type: "string", enum: ["shortText", "longText",
              "singleChoice", "multiChoice", "date", "phone", "email", "url",
              "number", "acknowledgement"]},
            required: {type: "boolean"},
            options: {type: "array", maxItems: 60, items: max(200)},
          })}})}}),
};

export const DEMO_SCHEMAS: Record<string, Record<string, unknown>> = {
  "demos.capability": strict(["organizerId"], {organizerId: id}),
  "demos.blueprint": strict(["organizerId", "blueprintId"],
    {organizerId: id, blueprintId: id}),
  "demos.saveBlueprint": strict(["requestId", "blueprintId",
    "expectedRevision", "organizerId", "evidenceRevision", "preview",
    "formCapabilityReview", "fieldMappings"], {
    requestId, blueprintId: id, organizerId: id,
    expectedRevision: {type: "integer", minimum: 0},
    opportunityId: {anyOf: [id, {type: "null"}]},
    evidenceRevision: id,
    preview: DEMO_PREVIEW_SCHEMA,
    formCapabilityReview: DEMO_REVIEW_SCHEMA,
    fieldMappings: DEMO_MAPPINGS_SCHEMA,
    setupPlan: {anyOf: [
      strict(["mode", "requirements"], {mode: {const: "manual"},
        requirements: {...requirements, minItems: 1}}),
      strict(["mode", "requirements", "templateId", "title"], {
        mode: {const: "template"}, requirements, templateId: id,
        title: text}),
      strict(["mode", "requirements", "form"], {mode: {const: "imported"},
        requirements, form: DEMO_READ_FORM_SCHEMA}),
    ]},
  }),
};
