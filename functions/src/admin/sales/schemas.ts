import {qualificationPolicyInputSchema} from "./qualificationPolicy";
import {COMMERCIAL_ACTION_SCHEMAS, COMMERCIAL_READ_SCHEMAS} from
  "../salesCommercial/schemas";
import Ajv, {type ValidateFunction} from "ajv";
import addFormats from "ajv-formats";
import {HttpsError} from "firebase-functions/v2/https";
import type {SalesMutationAction, SalesReadAction} from "./types";

type Schema = Record<string, unknown>;
const id: Schema = {
  type: "string",
  minLength: 1,
  maxLength: 96,
  pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$",
};
const requestId: Schema = {
  type: "string",
  minLength: 8,
  maxLength: 96,
  pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$",
};
const note: Schema = {type: "string", minLength: 1, maxLength: 2000};
const shortText: Schema = {type: "string", minLength: 1, maxLength: 160};
const nullableText = (maxLength: number): Schema => {
  return {type: ["string", "null"], maxLength};
};
const nullableId: Schema = {anyOf: [id, {type: "null"}]};
const dateTime: Schema = {type: "string", format: "date-time"};
const nullableDateTime: Schema = {anyOf: [dateTime, {type: "null"}]};
const revision: Schema = {
  type: "integer",
  minimum: 0,
  maximum: 1_000_000_000,
};
const listLimit: Schema = {type: "integer", minimum: 1, maximum: 50};
const cursor: Schema = {type: "string", minLength: 1, maxLength: 512};
const researchStatus: Schema = {
  enum: [
    "new",
    "needs_research",
    "ready_for_review",
    "qualified",
    "benchmark_only",
    "no_fit",
    "archived",
  ],
};
const taskKind: Schema = {
  enum: [
    "research",
    "reply",
    "follow_up",
    "demo",
    "pilot",
    "duplicate_review",
    "opt_out",
    "service_commitment",
  ],
};
const taskStatus: Schema = {enum: ["open", "completed", "cancelled"]};
const opportunityStage: Schema = {
  enum: [
    "new_enquiry",
    "ready_to_contact",
    "contacted",
    "in_conversation",
    "demo_arranged",
    "demo_completed",
    "pilot_agreed",
    "pilot_running",
    "commercial_discussion",
    "closed_won",
    "closed_lost",
  ],
};
const strict = (
  required: string[],
  properties: Record<string, unknown>,
): Schema => ({
  type: "object",
  additionalProperties: false,
  required,
  properties,
});
const page = (extra: Record<string, unknown> = {}): Schema =>
  strict([], {limit: listLimit, cursor, ...extra});

const historyEntry = strict(["sourceColumn", "sourceValue", "kind",
  "occurredAt", "dateSourceColumn", "dateSourceValue"], {
  sourceColumn: {type: "string", minLength: 1, maxLength: 160},
  sourceValue: {type: "string", minLength: 1, maxLength: 2000},
  kind: {enum: ["activity", "observation", "benchmark"]},
  occurredAt: {anyOf: [{type: "string", format: "date-time", maxLength: 48},
    {type: "null"}]},
  dateSourceColumn: {anyOf: [
    {type: "string", minLength: 1, maxLength: 160}, {type: "null"}]},
  dateSourceValue: {anyOf: [
    {type: "string", minLength: 1, maxLength: 160}, {type: "null"}]},
});
const historyPacket = {
  sourceId: id, contentHash: {type: "string", pattern: "^[a-f0-9]{64}$"},
  mappingVersion: id, promotionVersion: id,
  rows: {type: "array", minItems: 1, maxItems: 10,
    items: strict(["importId", "sourceRowId", "organizerId", "disposition",
      "reason", "entries"], {importId: id, sourceRowId: id, organizerId: id,
      disposition: {enum: ["promoted", "skipped", "review_needed"]},
      reason: {type: "string", minLength: 1, maxLength: 300},
      entries: {type: "array", minItems: 0, maxItems: 5,
        items: historyEntry}})},
};
const historyList = strict(["organizerId"], {organizerId: id,
  limit: {type: "integer", minimum: 1, maximum: 25}, cursor: id});

const contentHash: Schema = {type: "string", pattern: "^[a-f0-9]{64}$"};
const anyOf = (...options: Schema[]): Schema => ({anyOf: options});
/** Identity cells of an import row; each may hold several values. */
const importIdentity: Schema = {anyOf: [{type: "null"}, {
  type: "object",
  additionalProperties: false,
  properties: {
    instagram: nullableText(500),
    website: nullableText(500),
    email: nullableText(500),
    phone: nullableText(200),
    city: nullableText(160),
    contact: nullableText(2000),
  },
}]};
/** One reviewed batch of an import. */
const importBatch = {
  sourceId: id,
  contentHash,
  mappingVersion: id,
  createMissing: {type: "boolean"},
  rows: {
    type: "array",
    minItems: 1,
    maxItems: 25,
    items: strict(
      ["sourceRowId", "organizerId", "name", "researchStatus"],
      {
        sourceRowId: id,
        organizerId: nullableId,
        cohortIds: {type: "array", maxItems: 30,
          uniqueItems: true, items: id},
        name: shortText,
        researchStatus,
        summary: nullableText(1200),
        identity: importIdentity,
        originalCells: {type: "array", maxItems: 60,
          items: strict(["column", "value"], {
            column: {type: "string", maxLength: 160},
            value: {type: "string", maxLength: 2000},
          })},
        originalScore: {
          anyOf: [
            {
              type: "object",
              maxProperties: 12,
              propertyNames: {
                type: "string",
                maxLength: 64,
                pattern: "^[A-Za-z][A-Za-z0-9 _.-]*$",
              },
              additionalProperties: {
                anyOf: [
                  {type: "string", maxLength: 500},
                  {type: "number"},
                  {type: "boolean"},
                  {type: "null"},
                ],
              },
            },
            {type: "null"},
          ],
        },
      },
    ),
  },
};
/** A stored import row's index, and the details a person adds to it. */
const heldRowId: Schema = {type: "string", pattern: "^[0-9]{3}$"};
const heldLead = strict(["importId", "rowId", "name"], {
  importId: id,
  rowId: heldRowId,
  name: shortText,
  organizerId: nullableId,
  identity: importIdentity,
});

export const SALES_READ_SCHEMAS: Record<SalesReadAction, Schema> = {
  ...COMMERCIAL_READ_SCHEMAS,
  "imports.history.preview": strict(
    Object.keys(historyPacket), historyPacket),
  "imports.history.list": historyList,
  "imports.history.rows.list": historyList,
  "hosts.search": page({
    query: {
      type: "string",
      minLength: 2,
      maxLength: 80,
      // At least one word the search can use; names have spaces and accents.
      pattern: "[A-Za-z0-9]{2}",
    },
    ownerUid: id,
    researchStatus,
    city: shortText,
    stage: opportunityStage,
  }),
  "hosts.get": strict(["organizerId"], {organizerId: id}),
  "tasks.list": page({ownerUid: id, status: taskStatus, dueBefore: dateTime}),
  "opportunities.list": page({ownerUid: id, stage: opportunityStage}),
  "fields.list": strict([], {}),
  "outreach.status": strict([], {}),
  "receipts.get": strict(["requestId"], {requestId}),
  "intents.list": page({
    status: {enum: ["needs_identity_review", "linked", "dismissed"]},
  }),
  "contacts.list": strict(["organizerId"], {
    organizerId: id,
    limit: listLimit,
    cursor,
  }),
  "evidence.list": strict(["organizerId"], {
    organizerId: id,
    limit: listLimit,
    cursor,
  }),
  "evidenceProposals.list": strict(["organizerId"], {
    organizerId: id, limit: listLimit, cursor,
  }),
  // "held" lists the rows of applied imports that need contact details.
  "imports.list": strict([], {limit: {type: "integer", minimum: 1, maximum: 25},
    cursor: id, view: {enum: ["batches", "held"]}}),
  "imports.hosts": strict(["importId"], {importId: id}),
  "imports.preview": anyOf(
    strict(["sourceId", "contentHash", "mappingVersion", "rows"], importBatch),
    // The whole file, for a forecast that can't be applied.
    strict(["scope", "sourceId", "contentHash", "rows"], {
      scope: {const: "file"},
      sourceId: id,
      contentHash,
      createMissing: {type: "boolean"},
      rows: {
        type: "array",
        minItems: 1,
        maxItems: 500,
        items: strict(["sourceRowId", "organizerId", "name"], {
          sourceRowId: id,
          organizerId: nullableId,
          name: shortText,
          identity: importIdentity,
        }),
      },
    }),
    strict(["held"], {held: heldLead}),
  ),
  "imports.compensation.preview": strict(
    ["importId", "organizerId"], {importId: id, organizerId: id}),
};

const baseActionSchemas = {
  "hosts.create": strict(["organizerId", "requestId"], {
    organizerId: id,
    requestId,
  }),
  "hosts.update": strict(
    ["organizerId", "requestId", "expectedRevision", "patch"],
    {
      organizerId: id,
      requestId,
      expectedRevision: revision,
      patch: {
        type: "object",
        additionalProperties: false,
        minProperties: 1,
        properties: {
          researchStatus,
          assignedOwnerUid: nullableId,
          summary: nullableText(1200),
          nextAction: nullableText(320),
        },
      },
    },
  ),
  "tasks.upsert": strict(
    ["organizerId", "requestId", "expectedRevision", "task"],
    {
      organizerId: id,
      requestId,
      expectedRevision: revision,
      taskId: id,
      task: strict(["kind", "title", "dueAt", "ownerUid", "status"], {
        kind: taskKind,
        title: shortText,
        dueAt: nullableDateTime,
        contactId: nullableId,
        ownerUid: id,
        status: taskStatus,
      }),
    },
  ),
  "opportunities.upsert": strict(
    ["organizerId", "requestId", "expectedRevision", "fields"],
    {
      organizerId: id,
      requestId,
      expectedRevision: revision,
      opportunityId: id,
      financeAttestationId: id,
      transitionReason: {type: "string", minLength: 1, maxLength: 1000},
      fields: strict(
        ["motion", "stage", "ownerUid", "nextStep", "nextStepAt"],
        {
          motion: shortText,
          stage: opportunityStage,
          ownerUid: id,
          nextStep: nullableText(320),
          nextStepAt: nullableDateTime,
        },
      ),
    },
  ),
  "activities.log": strict(
    ["organizerId", "requestId", "type", "occurredAt", "note"],
    {
      organizerId: id,
      requestId,
      opportunityId: id,
      type: {
        enum: [
          "note",
          "reply",
          "call",
          "demo",
          "pilot",
          "correction",
          "outreach_sent_manual",
        ],
      },
      channel: {enum: ["email", "whatsapp", "instagram_dm", "other"]},
      attestation: {const: "sent_elsewhere_by_actor"},
      occurredAt: dateTime,
      note,
    },
  ),
  "fields.create": strict(["requestId", "field"], {
    requestId,
    field: strict(["fieldId", "label", "type", "recordType"], {
      fieldId: id,
      label: shortText,
      type: {enum: ["string", "number", "boolean", "date", "enum"]},
      recordType: {const: "account"},
      helpText: nullableText(320),
      enumOptions: {
        type: "array",
        maxItems: 20,
        uniqueItems: true,
        items: shortText,
      },
    }),
  }),
  "fields.setValue": strict(
    ["organizerId", "requestId", "expectedRevision", "fieldId", "value"],
    {
      organizerId: id,
      requestId,
      expectedRevision: revision,
      fieldId: id,
      value: {
        anyOf: [
          {type: "string", maxLength: 500},
          {type: "number"},
          {type: "boolean"},
          {type: "null"},
        ],
      },
    },
  ),
  "intents.link": strict(
    ["intentId", "organizerId", "requestId", "expectedRevision"],
    {intentId: id, organizerId: id, requestId, expectedRevision: revision},
  ),
  "imports.apply": anyOf(
    strict(["requestId", "previewHash", "sourceId", "contentHash",
      "mappingVersion", "rows"],
    {requestId, previewHash: contentHash, ...importBatch}),
    strict(["requestId", "previewHash", "sourceId", "held"],
      {requestId, previewHash: contentHash, sourceId: id, held: heldLead}),
    strict(["requestId", "sourceId", "dismiss"], {
      requestId, sourceId: id,
      dismiss: strict(["importId", "rowId", "reason"],
        {importId: id, rowId: heldRowId, reason: note}),
    }),
  ),
  "imports.compensation.apply": strict(
    ["importId", "organizerId", "requestId", "previewHash", "reason"],
    {importId: id, organizerId: id, requestId,
      previewHash: {type: "string", pattern: "^[a-f0-9]{64}$"},
      reason: note}),
  "contacts.upsert": strict(
    ["organizerId", "requestId", "expectedRevision", "contact", "relationship"],
    {
      organizerId: id,
      requestId,
      expectedRevision: revision,
      contactId: id,
      linkExisting: {type: "boolean"},
      importRowId: {type: "string", pattern: "^[a-f0-9]{64}$"},
      contact: strict(["displayName"], {displayName: shortText}),
      relationship: strict(["role", "decisionInfluence", "primary"], {
        role: shortText,
        decisionInfluence: {
          enum: ["unknown", "decision_maker", "influencer", "operator"],
        },
        primary: {type: "boolean"},
        endpoints: {
          type: "array",
          maxItems: 8,
          items: strict(["kind", "value", "verificationStatus"], {
            kind: {enum: ["email", "phone", "instagram", "website"]},
            value: {type: "string", minLength: 3, maxLength: 160},
            verificationStatus: {enum: ["unverified", "verified"]},
            evidenceId: nullableId,
          }),
        },
      }),
    },
  ),
  "evidence.add": strict(
    [
      "organizerId",
      "requestId",
      "claimKey",
      "sourceType",
      "sourceRef",
      "observedAt",
      "confidence",
    ],
    {
      organizerId: id,
      contactId: nullableId,
      requestId,
      claimKey: {
        enum: ["identity", "recurrence", "operation", "stack", "other"],
      },
      signalId: id,
      sourceType: {
        enum: ["first_party", "public_web", "human_note", "import_artifact"],
      },
      sourceRef: {type: "string", minLength: 1, maxLength: 320},
      observedAt: dateTime,
      validThrough: nullableDateTime,
      confidence: {enum: ["high", "medium", "low"]},
      normalizedValue: nullableText(500),
      excerpt: nullableText(500),
      basis: {enum: ["observed", "inferred"]},
    },
  ),
  "accounts.setSuppression": strict(
    ["organizerId", "requestId", "expectedRevision", "status", "reason"],
    {
      organizerId: id,
      requestId,
      expectedRevision: revision,
      status: {enum: ["clear", "held", "suppressed"]},
      reason: note,
    },
  ),
  "hosts.settleDuplicate": strict(
    ["organizerId", "requestId", "expectedRevision", "otherOrganizerId",
      "decision", "reason"],
    {
      organizerId: id,
      requestId,
      expectedRevision: revision,
      otherOrganizerId: id,
      decision: {enum: ["flag", "different", "merge", "undo"]},
      reason: note,
    },
  ),
  "contacts.setContactability": strict(
    [
      "organizerId",
      "contactId",
      "requestId",
      "expectedRevision",
      "status",
      "reason",
    ],
    {
      organizerId: id,
      contactId: id,
      requestId,
      expectedRevision: revision,
      status: {enum: ["unknown", "draft_reviewed", "held", "suppressed"]},
      reason: note,
      evidenceId: nullableId,
    },
  ),
};

export const SALES_ACTION_SCHEMAS: Record<SalesMutationAction, Schema> = {
  ...baseActionSchemas,
  ...COMMERCIAL_ACTION_SCHEMAS,
  "imports.history.apply": strict(
    [...Object.keys(historyPacket), "requestId", "previewHash"], {
      ...historyPacket, requestId: id,
      previewHash: {type: "string", pattern: "^[a-f0-9]{64}$"},
    }),
  "evidence.propose": baseActionSchemas["evidence.add"],
  "evidence.reviewProposal": strict(
    ["organizerId", "requestId", "proposalId", "expectedRevision",
      "decision", "reason"], {
      organizerId: id, requestId, proposalId: id,
      expectedRevision: revision,
      decision: {enum: ["accept", "reject"]}, reason: note,
      signalId: nullableId,
    }),
  "outreach.next": strict(["requestId", "limit"], {
    requestId,
    limit: {type: "integer", minimum: 1, maximum: 10},
    channel: {enum: ["email", "message"]},
  }),
  "outreach.confirm": strict(
    ["requestId", "organizerId", "draftId", "outcome", "occurredAt"], {
      requestId, organizerId: id, draftId: id,
      outcome: {enum: ["sent", "not_sent", "send_again"]},
      occurredAt: dateTime,
      reason: {enum: ["recipient_unavailable", "already_in_conversation",
        "account_restricted", "wording_rejected", "other"]},
      note,
    }),
  "qualification.policy.save": strict(
    ["requestId", "expectedRevision", "policy"], {
      requestId,
      expectedRevision: revision,
      policy: qualificationPolicyInputSchema,
    }),
  "outreach.templates.save": strict(
    ["requestId", "expectedRevision", "templates"], {
      requestId,
      expectedRevision: revision,
      templates: {type: "array", maxItems: 40, items: strict(
        ["templateId", "kind", "text", "offer"], {
          templateId: {type: "string", minLength: 1, maxLength: 96,
            pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$"},
          kind: {enum: ["capability", "cta"]},
          text: {type: "string", minLength: 1, maxLength: 500},
          offer: {enum: ["founding_place", null]},
        })},
    }),
  "outreach.policy.save": strict(["requestId", "expectedRevision", "policy"], {
    requestId,
    expectedRevision: revision,
    policy: strict(["timeZone", "rampStartsOn", "startingDailyCap",
      "weeklyIncrease", "maximumDailyCap", "followUpDays"], {
      timeZone: {type: "string", minLength: 1, maxLength: 64,
        pattern: "^[A-Za-z_]+(?:/[A-Za-z0-9_+-]+){0,2}$"},
      rampStartsOn: {type: "string", format: "date"},
      startingDailyCap: {type: "integer", minimum: 0, maximum: 200},
      weeklyIncrease: {type: "integer", minimum: 0, maximum: 200},
      maximumDailyCap: {type: "integer", minimum: 0, maximum: 200},
      followUpDays: {type: "integer", minimum: 1, maximum: 30},
    }),
  }),
};

const ajv = new Ajv({allErrors: true, strict: true});
addFormats(ajv);
const readValidators = Object.fromEntries(
  Object.entries(SALES_READ_SCHEMAS).map(([action, schema]) => [
    action,
    ajv.compile(schema),
  ]),
) as Record<SalesReadAction, ValidateFunction>;
const actionValidators = Object.fromEntries(
  Object.entries(SALES_ACTION_SCHEMAS).map(([action, schema]) => [
    action,
    ajv.compile(schema),
  ]),
) as Record<SalesMutationAction, ValidateFunction>;

export function validateSalesRead(
  action: SalesReadAction,
  payload: unknown,
): void {
  // A forecast sends every row of a file; previewSalesImport bounds a batch.
  const wholeFile = action === "imports.preview" &&
    (payload as {scope?: unknown} | null)?.scope === "file";
  assertValid(readValidators[action], payload, wholeFile ? 512 : 128);
}

/** The compiled payload validators, for callable() specs. */
export function salesActionValidator(action: SalesMutationAction):
  ValidateFunction {
  return actionValidators[action];
}
export function salesReadValidator(action: SalesReadAction):
  ValidateFunction {
  return readValidators[action];
}

export function validateSalesAction(
  action: SalesMutationAction,
  payload: unknown,
): void {
  assertValid(actionValidators[action], payload);
}

/** Refuses a payload its schema doesn't allow, naming each problem. */
export function assertValid(validator: ValidateFunction | undefined,
  payload: unknown, maxKib = 128): void {
  if (!validator) {
    throw new HttpsError("invalid-argument", "Unknown Sales action.");
  }
  let bytes: number;
  try {
    bytes = Buffer.byteLength(JSON.stringify(payload), "utf8");
  } catch {
    throw new HttpsError("invalid-argument", "Sales payload is not JSON.");
  }
  if (bytes > maxKib * 1024) {
    throw new HttpsError(
      "invalid-argument",
      `Sales payload exceeds the ${maxKib} KiB limit.`,
    );
  }
  if (validator(payload)) return;
  const detail = (validator.errors ?? [])
    .map((error) => {
      const property =
        error.keyword === "additionalProperties" ?
          String(error.params.additionalProperty) :
          "";
      const path = error.instancePath || "/";
      const fullPath = `${path}${property ? `/${property}` : ""}`;
      return `${fullPath}: ${error.message}`;
    })
    .join("; ");
  throw new HttpsError("invalid-argument", detail);
}
