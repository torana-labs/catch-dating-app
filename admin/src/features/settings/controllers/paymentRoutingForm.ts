import {brand} from "@catch/brand";
import type {ManagePaymentRoutingPolicyCallablePayload} from
  "../../../generated/contracts/managePaymentRoutingPolicyCallablePayload";
import type {ManagePaymentRoutingPolicyCallableResponse} from
  "../../../generated/contracts/managePaymentRoutingPolicyCallableResponse";

/**
 * Who collects each purpose, per scope: the default for every market, or one
 * country's market policy, which replaces that default for organizers there.
 * The server lists the built routes a scope may select (routeOptions), each
 * with its market, so the form never assumes a currency or country. At app
 * scope an unset purpose is off.
 */
export type RoutingPurpose = "eventAdmission" | "formFee" | "hostMembership";
export const routingPurposes: readonly RoutingPurpose[] =
  ["eventAdmission", "formFee", "hostMembership"];
export const routingPurposeLabels: Record<RoutingPurpose, string> = {
  eventAdmission: "Event tickets",
  formFee: "Form fees",
  hostMembership: "Host memberships",
};

export type RoutingSelection = NonNullable<
  ManagePaymentRoutingPolicyCallableResponse["formFee"]>;
export type RoutingPolicy = ManagePaymentRoutingPolicyCallableResponse;
export type RoutingReplacement = ManagePaymentRoutingPolicyCallablePayload & {
  action: "replace";
};
export type RouteOption = NonNullable<RoutingPolicy["routeOptions"]>[number];
export type RoutingRoute = RouteOption["route"];

export type RoutingChoice = "off" | "unsupported" | RoutingRoute;
export interface PurposeDraft {route: RoutingChoice; mode: "test" | "live"}
export type RoutingDraft = Record<RoutingPurpose, PurposeDraft>;

/** The scope a policy edits: null is the default for every market. */
export type RoutingScope = string | null;

export const modeOptions = [
  {value: "test", label: "Test mode"},
  {value: "live", label: "Live mode"},
] as const;

function providersText(option: RouteOption): string {
  const labels = option.providerLabels;
  return labels.length <= 1 ? labels.join("") :
    `${labels.slice(0, -1).join(", ")} or ${labels[labels.length - 1]}`;
}

/** How a route reads to an operator, from its money flow and providers. */
export function routeLabel(option: RouteOption): string {
  return option.moneyFlow === "hostCollected" ?
    `Host collects (organizer's ${providersText(option)})` :
    `${brand.name} splits (${providersText(option)})`;
}

function optionsOf(policy: RoutingPolicy): readonly RouteOption[] {
  return policy.routeOptions ?? [];
}

function optionFor(policy: RoutingPolicy, route: RoutingChoice):
  RouteOption | null {
  return optionsOf(policy).find((option) => option.route === route) ?? null;
}

/** The choices a purpose offers: off, then each built route for the scope. */
export function routeChoices(policy: RoutingPolicy):
  {value: RoutingChoice; label: string}[] {
  return [{value: "off", label: "Off"}, ...optionsOf(policy).map((option) =>
    ({value: option.route, label: routeLabel(option)}))];
}

/** Whether a draft route takes payments (not off and not a kept route). */
export function isEnabledChoice(route: RoutingChoice): route is RoutingRoute {
  return route !== "off" && route !== "unsupported";
}

export function storedSelection(policy: RoutingPolicy,
  purpose: RoutingPurpose): RoutingSelection | null {
  return policy[purpose] ?? null;
}

export function purposeDraftOf(policy: RoutingPolicy,
  selection: RoutingSelection | null): PurposeDraft {
  if (!selection || selection.route === "disabled") {
    return {route: "off", mode: "test"};
  }
  const option = optionFor(policy, selection.route);
  return {route: option && option.currency === selection.currency &&
    option.merchantCountry === selection.merchantCountry ?
    selection.route : "unsupported", mode: selection.mode};
}

export function draftFromPolicy(policy: RoutingPolicy): RoutingDraft {
  return Object.fromEntries(routingPurposes.map((purpose) =>
    [purpose, purposeDraftOf(policy, storedSelection(policy, purpose))])) as
    RoutingDraft;
}

/** How one stored selection reads to an operator. */
export function describeSelection(policy: RoutingPolicy,
  selection: RoutingSelection | null): {
  route: string; mode: "test" | "live" | null;
} {
  if (!selection || selection.route === "disabled") {
    return {route: "Off", mode: null};
  }
  const option = optionFor(policy, selection.route);
  const route = option && purposeDraftOf(policy, selection).route !==
    "unsupported" ? routeLabel(option) :
    `${selection.route} in ${selection.currency} (not offered here)`;
  return {route, mode: selection.mode};
}

function describeDraft(policy: RoutingPolicy, draft: PurposeDraft,
  stored: RoutingSelection | null): string {
  if (draft.route === "unsupported") {
    const current = describeSelection(policy, stored);
    return `${current.route}${current.mode ? ` · ${current.mode}` : ""}`;
  }
  if (draft.route === "off") return "Off";
  const option = optionFor(policy, draft.route);
  return `${option ? routeLabel(option) : draft.route} · ${draft.mode}`;
}

/**
 * The selection a draft saves. Unchanged purposes keep their stored value
 * exactly, so a null stays null and an unsupported route is preserved. A
 * chosen route saves its own market's currency and country.
 */
function selectionFromDraft(policy: RoutingPolicy, draft: PurposeDraft,
  stored: RoutingSelection | null): RoutingSelection | null {
  const before = purposeDraftOf(policy, stored);
  // A stored null and an explicit off both block at app scope; a null is
  // kept so an unchanged purpose saves exactly what was there.
  if (draft.route === "unsupported" ||
      draft.route === before.route &&
        (draft.route === "off" || draft.mode === before.mode)) {
    return stored;
  }
  if (draft.route === "off") return {route: "disabled"};
  const option = optionFor(policy, draft.route);
  if (!option) return stored;
  return {route: option.route, mode: draft.mode, currency: option.currency,
    merchantCountry: option.merchantCountry};
}

export function replacementFromDraft(policy: RoutingPolicy,
  draft: RoutingDraft): RoutingReplacement {
  const next = (purpose: RoutingPurpose) => selectionFromDraft(policy,
    draft[purpose], storedSelection(policy, purpose));
  const countryIsoCode = policy.countryIsoCode ?? null;
  return {action: "replace", organizerId: null,
    ...(countryIsoCode === null ? {} : {countryIsoCode}),
    expectedRevision: policy.revision, formFee: next("formFee"),
    eventAdmission: next("eventAdmission"),
    hostMembership: next("hostMembership")};
}

export interface RoutingDiffRow {
  purpose: RoutingPurpose;
  field: string;
  before: string;
  after: string;
  changed: boolean;
}

/**
 * Before any app policy is saved, form fees follow each organizer's own
 * Razorpay connection, in that connection's mode. Saving the first policy
 * replaces that with the one selection chosen here.
 */
export function followsLegacyConnections(policy: RoutingPolicy,
  purpose: RoutingPurpose): boolean {
  return policy.revision === 0 && purpose === "formFee" &&
    (policy.countryIsoCode ?? null) === null;
}
export const legacyFormFeeLabel =
  "Each organizer's own Razorpay connection, in its mode (no app policy yet)";

/**
 * A market without a saved policy follows the default for every market.
 * Saving its first policy replaces that default for all three purposes in
 * that country, so a purpose left off there stops taking payments.
 */
export function followsMarketDefault(policy: RoutingPolicy): boolean {
  return policy.revision === 0 && (policy.countryIsoCode ?? null) !== null;
}
export const marketDefaultLabel = "Same as the default for every market";

function inheritedLabel(policy: RoutingPolicy, purpose: RoutingPurpose):
  string | null {
  return followsMarketDefault(policy) ? marketDefaultLabel :
    followsLegacyConnections(policy, purpose) ? legacyFormFeeLabel : null;
}

export function routingDiff(policy: RoutingPolicy, draft: RoutingDraft):
  RoutingDiffRow[] {
  return routingPurposes.map((purpose) => {
    const stored = storedSelection(policy, purpose);
    const before = inheritedLabel(policy, purpose) ??
      describeDraft(policy, purposeDraftOf(policy, stored), stored);
    const after = describeDraft(policy, draft[purpose], stored);
    return {purpose, field: routingPurposeLabels[purpose], before, after,
      changed: before !== after};
  });
}

export interface RoutingConfirmation {
  id: string;
  purpose: RoutingPurpose;
  phrase: string;
  reason: string;
}

/**
 * Typed confirmations for the changes that can move real money: turning a
 * purpose live or off, and choosing a split, which needs Catch's platform
 * account and the platform commercial terms.
 */
export function requiredConfirmations(policy: RoutingPolicy,
  draft: RoutingDraft): RoutingConfirmation[] {
  const confirmations: RoutingConfirmation[] = [];
  const market = policy.countryIsoCode ?? null;
  for (const purpose of routingPurposes) {
    const before = purposeDraftOf(policy, storedSelection(policy, purpose));
    const after = draft[purpose];
    const label = routingPurposeLabels[purpose].toLowerCase();
    const enabled = isEnabledChoice(after.route);
    const inherited = inheritedLabel(policy, purpose) !== null;
    const wasLive = !inherited && before.route !== "off" &&
      before.mode === "live";
    const wasOn = inherited || before.route !== "off";
    if (after.route === "off" && wasOn) {
      confirmations.push({id: `${purpose}.off`, purpose,
        phrase: `${label} off`,
        reason: `${routingPurposeLabels[purpose]} will stop taking ` +
          "automatic payments for every organizer " +
          `${market ? `in ${market} ` : ""}without their own override.`});
    }
    if (enabled && after.mode === "live" && !wasLive) {
      confirmations.push({id: `${purpose}.live`, purpose,
        phrase: `${label} live`,
        reason: `${routingPurposeLabels[purpose]} will take real payments.`});
    }
    const option = enabled ? optionFor(policy, after.route) : null;
    if (option?.moneyFlow === "platformSplit" && before.route !== after.route) {
      confirmations.push({id: `${purpose}.split`, purpose,
        phrase: `${label} split`,
        reason: `${routingPurposeLabels[purpose]} will be collected on ` +
          `${brand.name}'s platform account and split through ` +
          `${providersText(option)}. Split payments stay unavailable until ` +
          "platform commercial terms are saved and the platform account is " +
          "set up."});
    }
  }
  return confirmations;
}

/** Purposes that would be live after this draft is saved. */
export function livePurposes(draft: RoutingDraft): RoutingPurpose[] {
  return routingPurposes.filter((purpose) => draft[purpose].route !== "off" &&
    draft[purpose].mode === "live");
}

export function confirmationsSatisfied(
  confirmations: RoutingConfirmation[], typed: Record<string, string>):
  boolean {
  return confirmations.every((confirmation) =>
    (typed[confirmation.id] ?? "").trim().toLowerCase() ===
      confirmation.phrase);
}
