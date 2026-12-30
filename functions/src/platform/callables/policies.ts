import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import {
  type AdminContext,
  type AdminRoleClaim,
  requireAdminRole,
} from "../access/adminAuth";
import type {OrganizerDocument} from
  "../generated/firestoreAdminTypes";
import {assertOrganizerCan} from "../access/organizerManagerAuthority";
import type {OrganizerNeed} from "../access/organizerPermissions";
import {readRecord} from
  "../records/checkedReads";
import {validateOrganizerDocument} from
  "../generated/validators/organizerDocument";

/**
 * Who may call a callable (STR-10, issue #2532). Every callable built with
 * `callable()` names one: there is no default. A policy checks the request
 * before the payload is read, so an unauthenticated caller never learns the
 * payload's shape, then optionally checks the validated payload (for
 * example, the organiser it names), and returns the actor the handler gets.
 */
export interface CallablePolicy<P, A> {
  /** Shown in review and in failures; names what the policy admits. */
  readonly name: string;
  /** Checks the request alone, before the payload is validated. */
  authorizeRequest(request: CallableRequest<unknown>): A | Promise<A>;
  /** Checks the validated payload; returns the actor the handler gets. */
  authorizeData?(request: CallableRequest<unknown>, data: P, actor: A):
    A | Promise<A>;
}

/** A policy the request alone decides; see HandlerSpec in callable.ts. */
export type RequestPolicy = CallablePolicy<never, unknown> &
  {authorizeData?: undefined};

/** The signed-in caller's uid. */
export interface SignedInActor {
  uid: string;
}

function signedInUid(request: CallableRequest<unknown>): string {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "You must be signed in.");
  return uid;
}

/**
 * Any signed-in account, for their own things or for something open to every
 * account. A callable that admits fewer people names them below instead.
 */
export const signedIn = {
  name: "signedIn",
  authorizeRequest: (request: CallableRequest<unknown>) =>
    ({uid: signedInUid(request)}),
} satisfies CallablePolicy<unknown, SignedInActor>;

/**
 * People only the stored records can confirm. The wrapper asks them to sign
 * in; the handler reads the records, once and often inside the transaction
 * that writes. The Function sweep checks the name against its practice people;
 * docs/testing/function_sweep.md says what that can and can't show.
 */
function confirmedByHandler(name: string) {
  return {...signedIn, name};
}

/**
 * One callable's own group, when no name below fits. A group that a second
 * callable needs gets a name instead.
 * @param {string} who The people it admits.
 * @return {CallablePolicy} The policy.
 */
export function confirmedPeople(who: string) {
  return confirmedByHandler(`confirmed(${who})`);
}

/**
 * Any signed-in account, within a limit the handler sets on what it answers
 * or saves, so no account is refused outright.
 * @param {string} limit The limit.
 * @return {CallablePolicy} The policy.
 */
export function signedInWithin(limit: string) {
  return confirmedByHandler(`signedIn(${limit})`);
}

/**
 * The people [policy] admits, once they have confirmed a phone number with a
 * code. The handler checks the phone and says how to confirm it.
 * @param {RequestPolicy} policy The people.
 * @return {CallablePolicy} The policy.
 */
export function withPhone<P extends RequestPolicy>(policy: P) {
  return {...policy, name: `${policy.name}, phone confirmed`};
}

/** An owner or manager of the organizer. */
export const organizerManagers = confirmedByHandler("organizerManagers");
/** The organizer's owner alone. */
export const organizerOwner = confirmedByHandler("organizerOwner");
/** An owner or manager of the organizer that runs the event. */
export const eventManagers = confirmedByHandler("eventManagers");
/** An event's managers, and staff given a duty that covers the action. */
export const eventTeam = confirmedByHandler("eventTeam");
/** A program's managers, and staff given a duty that covers the action. */
export const programTeam = confirmedByHandler("programTeam");
/** A program's managers alone. */
export const programManagers = confirmedByHandler("programManagers");
/** Someone who booked, joined or checked in to the event. */
export const eventGuests = confirmedByHandler("eventGuests");
/** The event's guests and its team, in the same place. */
export const eventGuestsAndTeam = confirmedByHandler("eventGuestsAndTeam");
/** The person the record belongs to: their booking, review or invitation. */
export const recordOwner = confirmedByHandler("recordOwner");
/** Someone the event's own rules admit. */
export const eligibleGuests = confirmedByHandler("eligibleGuests");
/** Either side of a conversation or an invitation between two people. */
export const eitherSide = confirmedByHandler("eitherSide");
/** The manager who started the practice run. */
export const rehearsalHost = confirmedByHandler("rehearsalHost");
/** The team behind a scheduled message: its event's or its program's. */
export const momentTeam = confirmedByHandler("momentTeam");
/** A signed-in person holding a private demo's link. */
export const demoGuests = confirmedByHandler("demoGuests");
/** An approved sales partner. */
export const salesPartners = confirmedByHandler("salesPartners");

/**
 * A Catch admin holding one of [roles] (`requireAdminRole`).
 * @param {AdminRoleClaim[]} roles The admitted admin role claims.
 * @return {CallablePolicy} The policy.
 */
export function adminRoles(roles: readonly AdminRoleClaim[]) {
  if (roles.length === 0) {
    throw new Error("adminRoles needs at least one role.");
  }
  return {
    name: `adminRoles(${roles.join(",")})`,
    authorizeRequest: (request: CallableRequest<unknown>) =>
      requireAdminRole(request, roles),
  } satisfies CallablePolicy<unknown, AdminContext>;
}

/**
 * Sales staff. The token's role opens the door; the handler then reads the
 * account again, so a role taken away stops working at once.
 */
export const salesTeam =
  {...adminRoles(["admin", "adminOwner", "salesStaff"]), name: "salesTeam"};
/** Sales staff who may work every account: admins and the Admin Owner. */
export const salesManagers = confirmedByHandler("salesManagers");
/**
 * The Admin Owner. The handler reads the current role, not the token's, so a
 * role just given or taken away counts at once.
 */
export const adminOwner = confirmedByHandler("adminOwner");

/**
 * Whoever holds the secret link, signed in or not. The handler checks the
 * link: a guest's own page, an invitation, a private demo.
 * @param {string} link Which link opens it.
 * @return {CallablePolicy} The policy.
 */
export function linkHolder(link: string) {
  return {
    name: `linkHolder(${link})`,
    authorizeRequest: (request: CallableRequest<unknown>) =>
      ({uid: request.auth?.uid ?? null}),
  } satisfies CallablePolicy<unknown, PublicActor>;
}

/**
 * The people [policy] admits, and whoever holds a secret link that stands in
 * for signing in. The handler checks whichever the caller brings.
 * @param {RequestPolicy} policy The signed-in people.
 * @param {string} link Which link opens it instead.
 * @return {CallablePolicy} The policy.
 */
export function orLinkHolder(policy: RequestPolicy, link: string) {
  const holder = linkHolder(link);
  return {...holder, name: `${policy.name} or ${holder.name}`};
}

/** A manager of the organiser the payload names, with that organiser. */
export interface OrganizerManagerActor {
  uid: string;
  organizerId: string;
  organizer: OrganizerDocument;
}

/**
 * Someone on the team of the organiser [select] reads from the payload who
 * can do what the action needs, by the organiser's own permissions. A check
 * that must share a transaction with the write stays a customPolicy.
 * @param {Function} select The organiser id in the validated payload.
 * @param {OrganizerNeed} need What the action needs, or how to read it from
 *   the payload. Required, so no callable forgets to say.
 * @param {Function} firestore Firestore, injectable for tests.
 * @return {CallablePolicy} The policy.
 */
export function organizerManager<P>(select: (data: P) => string,
  need: OrganizerNeed | ((data: P) => OrganizerNeed),
  firestore: () => FirebaseFirestore.Firestore = () => admin.firestore()):
  CallablePolicy<P, OrganizerManagerActor> {
  return {
    name: "organizerManager",
    authorizeRequest: (request) => ({uid: signedInUid(request),
      organizerId: "", organizer: {} as OrganizerDocument}),
    authorizeData: async (_request, data, actor) => {
      const organizerId = select(data);
      const snap = await firestore().collection("organizers")
        .doc(organizerId).get();
      if (!snap.exists) {
        throw new HttpsError("not-found", "Organizer not found.");
      }
      const organizer = readRecord(snap, validateOrganizerDocument);
      assertOrganizerCan(organizer, actor.uid,
        typeof need === "function" ? need(data) : need);
      return {uid: actor.uid, organizerId, organizer};
    },
  };
}

/** A caller of a deliberately open callable; uid when signed in. */
export interface PublicActor {
  uid: string | null;
}

/**
 * Open to anyone, signed in or not. The reason is required so an open
 * endpoint always says why it is open.
 * @param {string} reason Why this callable needs no sign-in.
 * @return {CallablePolicy} The policy.
 */
export function publicCallable(reason: string) {
  if (reason.trim().length < 10) {
    throw new Error("publicCallable needs a reason of at least 10 characters.");
  }
  return {
    name: `public(${reason})`,
    authorizeRequest: (request: CallableRequest<unknown>) =>
      ({uid: request.auth?.uid ?? null}),
  } satisfies CallablePolicy<unknown, PublicActor>;
}

/**
 * A named check this file has no policy for yet: authorisation inside a
 * transaction, a guest secret, a signed link. The sign-in requirement is
 * still stated, and the name appears in review. Promote a check that
 * repeats to a named policy here.
 * @param {string} name What the check admits.
 * @param {object} check Whether sign-in is required, and the checks.
 * @return {CallablePolicy} The policy.
 */
export function customPolicy<P, A>(name: string, check: {
  requiresSignIn: boolean;
  authorize: (request: CallableRequest<unknown>, data: P,
    uid: string | null) => A | Promise<A>;
}): CallablePolicy<P, A> {
  return {
    name: `custom(${name})`,
    authorizeRequest: (request) => {
      const uid = check.requiresSignIn ? signedInUid(request) :
        request.auth?.uid ?? null;
      // The actor is decided once the payload is known.
      return {uid} as unknown as A;
    },
    authorizeData: (request, data, actor) => check.authorize(request, data,
      (actor as unknown as {uid: string | null}).uid),
  };
}
