import {brand} from "@catch/brand";
import {currencyExponent, formatMinorAmount, homeCurrency} from
  "../../../shared/config/money";
import type {CommercialTerms} from "../../../generated/contracts/commercialTerms";
import type {CommercialTermsOverride} from
  "../../../generated/contracts/commercialTermsOverride";

/**
 * Commercial terms as an operator edits them. A draft holds what the terms
 * store, in basis points, paise and days; the fields show percentages and
 * home-currency amounts. Platform terms set every field; an organizer
 * override sets only the fields it lists, and the rest inherit.
 */
export type TermsPurpose = keyof CommercialTerms["purposes"];
export const termsPurposes: readonly TermsPurpose[] =
  ["eventAdmission", "formFee", "hostMembership"];
export const termsPurposeLabels = {
  eventAdmission: "Event tickets",
  formFee: "Form fees",
  hostMembership: "Host memberships",
} as const satisfies Record<TermsPurpose, string>;

export type TermsFieldId =
  | "rate" | "cap" | "cycleDays" | "base" | "taxTreatment" | "trialDays"
  | "toolsOnlyFee" | "gatewayFeeBearer"
  | `${TermsPurpose}.counts` | `${TermsPurpose}.atSource`;

export type TermsFieldKind = "percent" | "money" | "moneyOrNoCap" | "days" |
  "choice";

export type TermsValue = number | string | boolean | null;
export interface TermsFieldOption {value: string | boolean; label: string}

export interface TermsField {
  id: TermsFieldId;
  label: string;
  group: "Commission" | "Trial and tools-only fee" | "Gateway fees" |
    "Event tickets" | "Form fees" | "Host memberships";
  kind: TermsFieldKind;
  helperText?: string;
  options?: readonly TermsFieldOption[];
}

/** What each field is set to, null while it is empty; an absent key inherits. */
export type TermsDraft = Partial<Record<TermsFieldId, TermsValue>>;

const baseOptions = [
  {value: "netOfRefunds", label: "Net of refunds"},
  {value: "gross", label: "All sales, refunds included"},
] as const;
const taxOptions = [
  {value: "exclusive", label: "Before GST"},
  {value: "inclusive", label: "Including GST"},
] as const;
const bearerOptions = [
  {value: "host", label: "The host"},
  {value: "platform", label: brand.name},
] as const;
const countsOptions = [
  {value: true, label: "Counts toward commission"},
  {value: false, label: "Does not count"},
] as const;

export const termsFields: readonly TermsField[] = [
  {id: "rate", label: "Commission rate", group: "Commission", kind: "percent",
    helperText: "Percent of sales, like 5 or 4.5."},
  {id: "cap", label: "Cap per cycle", group: "Commission",
    kind: "moneyOrNoCap",
    helperText: `In ${homeCurrency} per host per cycle. Leave empty for no cap.`},
  {id: "cycleDays", label: "Cycle length", group: "Commission", kind: "days",
    helperText: "Days, counted from when the trial ends."},
  {id: "base", label: "Commission counts", group: "Commission", kind: "choice",
    options: baseOptions},
  {id: "taxTreatment", label: "GST", group: "Commission", kind: "choice",
    options: taxOptions,
    helperText: `Before GST adds GST on top when ${brand.name} charges it.`},
  {id: "trialDays", label: "Trial", group: "Trial and tools-only fee",
    kind: "days", helperText: "Days from the host's first event."},
  {id: "toolsOnlyFee", label: "Tools-only fee", group:
    "Trial and tools-only fee", kind: "money",
  helperText: `In ${homeCurrency} per cycle, with GST treated the same way.`},
  {id: "gatewayFeeBearer", label: "Gateway fees paid by", group:
    "Gateway fees", kind: "choice", options: bearerOptions},
  ...termsPurposes.flatMap((purpose): TermsField[] => [
    {id: `${purpose}.counts`, label: "Commission", group:
      termsPurposeLabels[purpose], kind: "choice", options: countsOptions},
    {id: `${purpose}.atSource`, label: "Fee we take from each payment", group:
      termsPurposeLabels[purpose], kind: "percent",
    helperText: `Only when ${brand.name} splits the payment. Use 0 for none.`},
  ]),
];

export const termsFieldById = new Map(termsFields.map((field) =>
  [field.id, field]));

function valueOf(terms: CommercialTerms, id: TermsFieldId): TermsValue {
  switch (id) {
  case "rate": return terms.commission.rateBasisPoints;
  case "cap": return terms.commission.capMinor;
  case "cycleDays": return terms.commission.cycleDays;
  case "base": return terms.commission.base;
  case "taxTreatment": return terms.commission.taxTreatment;
  case "trialDays": return terms.trial.days;
  case "toolsOnlyFee": return terms.toolsOnly.feeMinor;
  case "gatewayFeeBearer": return terms.gatewayFeeBearer;
  default: {
    const [purpose, part] = id.split(".") as [TermsPurpose, string];
    return part === "counts" ?
      terms.purposes[purpose].countsTowardCommission :
      terms.purposes[purpose].atSourceFeeBasisPoints;
  }
  }
}

/** The value an override sets for one field, or undefined to inherit. */
function overrideValueOf(terms: CommercialTermsOverride,
  id: TermsFieldId): TermsValue | undefined {
  switch (id) {
  case "rate": return terms.commission?.rateBasisPoints;
  case "cap": return terms.commission && "capMinor" in terms.commission ?
    terms.commission.capMinor ?? null : undefined;
  case "cycleDays": return terms.commission?.cycleDays;
  case "base": return terms.commission?.base;
  case "taxTreatment": return terms.commission?.taxTreatment;
  case "trialDays": return terms.trial?.days;
  case "toolsOnlyFee": return terms.toolsOnly?.feeMinor;
  case "gatewayFeeBearer": return terms.gatewayFeeBearer;
  default: {
    const [purpose, part] = id.split(".") as [TermsPurpose, string];
    const entry = terms.purposes?.[purpose];
    return part === "counts" ? entry?.countsTowardCommission :
      entry?.atSourceFeeBasisPoints;
  }
  }
}

/** Commercial terms are the platform's billing terms, so their amounts are in
 * the home currency the market catalog names. */
const termsCurrency = homeCurrency;

export function formatTermsValue(id: TermsFieldId, value: TermsValue):
  string {
  const field = termsFieldById.get(id)!;
  switch (field.kind) {
  case "percent": return `${trimNumber(Number(value) / 100)}%`;
  case "money": return formatMinorAmount(Number(value), termsCurrency);
  case "moneyOrNoCap": return value === null ? "No cap" :
    formatMinorAmount(Number(value), termsCurrency);
  case "days": return `${value} day${value === 1 ? "" : "s"}`;
  case "choice": return field.options?.find((option) =>
    option.value === value)?.label ?? String(value);
  }
}

function trimNumber(value: number): string {
  return Number.isInteger(value) ? String(value) :
    value.toFixed(2).replace(/0+$/u, "").replace(/\.$/u, "");
}

export function draftFromTerms(terms: CommercialTerms): TermsDraft {
  return Object.fromEntries(termsFields.map((field) =>
    [field.id, valueOf(terms, field.id)]));
}

export function draftFromOverride(terms: CommercialTermsOverride | null):
  TermsDraft {
  const draft: TermsDraft = {};
  for (const field of termsFields) {
    const value = terms ? overrideValueOf(terms, field.id) : undefined;
    if (value !== undefined) draft[field.id] = value;
  }
  return draft;
}

/** What is wrong with a field's value, for the operator; null when it can be saved. */
export function termsFieldProblem(id: TermsFieldId, value: TermsValue):
  string | null {
  const field = termsFieldById.get(id)!;
  const within = (min: number, max: number) => typeof value === "number" &&
    value >= min && value <= max;
  switch (field.kind) {
  case "percent": {
    const max = id === "rate" ? 100 : 99.99;
    return within(0, max * 100) ? null :
      `${label(field)} must be a percentage from 0 to ${max}.`;
  }
  case "moneyOrNoCap":
  case "money":
    return value === null && field.kind === "moneyOrNoCap" ||
      within(0, 1_000_000_000 * 10 ** currencyExponent(termsCurrency)) ? null :
      `${label(field)} must be an amount in ${termsCurrency}.`;
  case "days": {
    const min = id === "cycleDays" ? 1 : 0;
    return within(min, 366) ? null :
      `${label(field)} must be ${min} to 366 days.`;
  }
  case "choice":
    return field.options?.some((option) => option.value === value) ? null :
      `Choose a value for ${label(field)}.`;
  }
}

function label(field: TermsField): string {
  return field.group === field.label || !field.id.includes(".") ?
    field.label : `${field.group}: ${field.label.toLowerCase()}`;
}

type ParseResult<T> = {terms: T; errors: []} | {terms: null; errors: string[]};

function draftProblems(draft: TermsDraft, ids: TermsFieldId[]): string[] {
  return ids.map((id) => termsFieldProblem(id, draft[id] ?? null))
    .filter((problem) => problem !== null);
}

export function termsFromDraft(draft: TermsDraft):
  ParseResult<CommercialTerms> {
  const errors = draftProblems(draft, termsFields.map((f) => f.id));
  if (errors.length > 0) return {terms: null, errors};
  const v = (id: TermsFieldId) => draft[id] ?? null;
  const purpose = (key: TermsPurpose) => ({
    countsTowardCommission: v(`${key}.counts`) as boolean,
    atSourceFeeBasisPoints: v(`${key}.atSource`) as number,
  });
  return {errors: [], terms: {
    currency: termsCurrency,
    commission: {rateBasisPoints: v("rate") as number,
      capMinor: v("cap") as number | null, cycleDays: v("cycleDays") as number,
      cycleAnchor: "trialEnd",
      base: v("base") as CommercialTerms["commission"]["base"],
      taxTreatment: v("taxTreatment") as
        CommercialTerms["commission"]["taxTreatment"]},
    trial: {days: v("trialDays") as number, anchor: "firstEvent"},
    toolsOnly: {feeMinor: v("toolsOnlyFee") as number},
    gatewayFeeBearer: v("gatewayFeeBearer") as
      CommercialTerms["gatewayFeeBearer"],
    purposes: {eventAdmission: purpose("eventAdmission"),
      formFee: purpose("formFee"), hostMembership: purpose("hostMembership")},
  }};
}

export function overrideFromDraft(draft: TermsDraft):
  ParseResult<CommercialTermsOverride> {
  const errors = draftProblems(draft,
    termsFields.map((f) => f.id).filter((id) => id in draft));
  if (errors.length > 0) return {terms: null, errors};
  const override: CommercialTermsOverride = {};
  const commission: NonNullable<CommercialTermsOverride["commission"]> = {};
  const set = <K extends keyof typeof commission>(key: K, id: TermsFieldId) => {
    if (id in draft) commission[key] = draft[id] as never;
  };
  set("rateBasisPoints", "rate");
  set("capMinor", "cap");
  set("cycleDays", "cycleDays");
  set("base", "base");
  set("taxTreatment", "taxTreatment");
  if (Object.keys(commission).length > 0) override.commission = commission;
  if ("trialDays" in draft) {
    override.trial = {days: draft["trialDays"] as number};
  }
  if ("toolsOnlyFee" in draft) {
    override.toolsOnly = {feeMinor: draft["toolsOnlyFee"] as number};
  }
  if ("gatewayFeeBearer" in draft) {
    override.gatewayFeeBearer = draft["gatewayFeeBearer"] as
      CommercialTerms["gatewayFeeBearer"];
  }
  const purposes: NonNullable<CommercialTermsOverride["purposes"]> = {};
  for (const purpose of termsPurposes) {
    const entry: NonNullable<typeof purposes[TermsPurpose]> = {};
    if (`${purpose}.counts` in draft) {
      entry.countsTowardCommission = draft[`${purpose}.counts`] as boolean;
    }
    if (`${purpose}.atSource` in draft) {
      entry.atSourceFeeBasisPoints = draft[`${purpose}.atSource`] as number;
    }
    if (Object.keys(entry).length > 0) purposes[purpose] = entry;
  }
  if (Object.keys(purposes).length > 0) override.purposes = purposes;
  return {errors: [], terms: override};
}

export interface TermsDiffRow {
  id: TermsFieldId;
  field: string;
  before: string;
  after: string;
  changed: boolean;
}

function fieldTitle(field: TermsField): string {
  return field.id.includes(".") ? `${field.group}: ${field.label}` :
    field.label;
}

/** Every platform field, before and after; unsaved terms read "Not set". */
export function platformTermsDiff(before: CommercialTerms | null,
  after: CommercialTerms): TermsDiffRow[] {
  return termsFields.map((field) => {
    const next = formatTermsValue(field.id, valueOf(after, field.id));
    const previous = before ?
      formatTermsValue(field.id, valueOf(before, field.id)) : "Not set";
    return {id: field.id, field: fieldTitle(field), before: previous,
      after: next, changed: previous !== next};
  });
}

/**
 * One organizer's fields before and after an override change. An unset
 * field reads as inherited, with the platform value it inherits.
 */
export function overrideTermsDiff(platform: CommercialTerms | null,
  before: CommercialTermsOverride | null, after: CommercialTermsOverride):
  TermsDiffRow[] {
  const show = (terms: CommercialTermsOverride | null, id: TermsFieldId) => {
    const value = terms ? overrideValueOf(terms, id) : undefined;
    if (value !== undefined) return formatTermsValue(id, value);
    return platform ?
      `Inherited (${formatTermsValue(id, valueOf(platform, id))})` :
      "Inherited";
  };
  return termsFields.map((field) => {
    const previous = show(before, field.id);
    const next = show(after, field.id);
    return {id: field.id, field: fieldTitle(field), before: previous,
      after: next, changed: previous !== next};
  });
}

/** Display rows for stored terms; an override shows inherited fields too. */
export function termsSummaryRows(platform: CommercialTerms | null,
  override: CommercialTermsOverride | null, scope: "platform" | "organizer"):
  Array<{id: TermsFieldId; field: string; value: string; inherited: boolean}> {
  return termsFields.map((field) => {
    const own = scope === "organizer" && override ?
      overrideValueOf(override, field.id) : undefined;
    if (scope === "organizer" && own === undefined) {
      return {id: field.id, field: fieldTitle(field), inherited: true,
        value: platform ? `Inherited (${formatTermsValue(field.id,
          valueOf(platform, field.id))})` : "Inherited"};
    }
    const value = scope === "organizer" ? own! :
      platform ? valueOf(platform, field.id) : undefined;
    return {id: field.id, field: fieldTitle(field), inherited: false,
      value: value === undefined ? "Not set" :
        formatTermsValue(field.id, value)};
  });
}

/** Field names that differ between two stored revisions of one scope. */
export function revisionChanges(scope: "platform" | "organizer",
  previous: CommercialTerms | CommercialTermsOverride | null,
  next: CommercialTerms | CommercialTermsOverride): string[] {
  return termsFields.filter((field) => {
    const read = (terms: CommercialTerms | CommercialTermsOverride | null) => {
      if (!terms) return undefined;
      return scope === "platform" ?
        valueOf(terms as CommercialTerms, field.id) :
        overrideValueOf(terms as CommercialTermsOverride, field.id);
    };
    return read(previous) !== read(next);
  }).map(fieldTitle);
}
