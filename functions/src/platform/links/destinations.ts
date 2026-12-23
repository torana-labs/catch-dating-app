/**
 * Where a site link may lead. A destination is one of a fixed list of kinds
 * and an id, never an address, so a link can't be turned into an open
 * redirect. Each kind has one builder here, and a builder reads whether the
 * destination is anonymous from the destination's own record: a sender can
 * neither choose nor override it.
 */

type DestinationKind = "hostHome" | "form";

/** What a link record stores about where it leads. */
export interface StoredDestination {
  kind: DestinationKind;
  /** Null for a kind with only one page. */
  id: string | null;
}

declare const builtHere: unique symbol;

/** A destination made by a builder in this file; no other code can make one. */
export interface LinkDestination extends StoredDestination {
  /** Opens are counted in total only, and no link names its recipient. */
  readonly anonymous: boolean;
  readonly [builtHere]: true;
}

function destination(kind: DestinationKind, id: string | null,
  anonymous: boolean): LinkDestination {
  return {kind, id, anonymous} as LinkDestination;
}

/** The page that tells organizers about the product. */
export function hostHomeDestination(): LinkDestination {
  return destination("hostHome", null, false);
}

const FORM_ID = /^[A-Za-z0-9_-]{1,160}$/u;

/**
 * A form's public page. `version` is the published version people answer:
 * its identityPolicy decides whether the link is anonymous, and a missing or
 * unknown policy counts as anonymous.
 */
export function formDestination(publicFormId: string,
  version: {definition?: {identityPolicy?: unknown}}): LinkDestination {
  if (!FORM_ID.test(publicFormId)) {
    throw new Error("A form link needs a public form id.");
  }
  const identified = ["emailVerified", "phoneVerified",
    "emailOrPhoneVerified", "catchAccount"];
  const policy = version.definition?.identityPolicy;
  return destination("form", publicFormId,
    typeof policy !== "string" || !identified.includes(policy));
}

/** The path a stored destination leads to, or null for one we don't know. */
export function destinationPath(stored: unknown): string | null {
  const {kind, id} = (stored ?? {}) as Partial<StoredDestination>;
  if (kind === "hostHome") return "/host/";
  if (kind === "form" && typeof id === "string" && FORM_ID.test(id)) {
    return `/f/${id}/`;
  }
  return null;
}
