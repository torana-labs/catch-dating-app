import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerDocument} from "../../../platform/generated/firestoreAdminTypes";
import type {
  OrganizerOwnerViewCallableResponse,
} from "../../../platform/generated/organizerOwnerViewCallableResponse";
import {isOrganizerManager, isOrganizerOwner} from
  "../../../platform/access/organizerHosts";
import {organizerCan} from
  "../../../platform/access/organizerPermissions";
import {PAGE_CAPABILITY_NEEDS} from
  "../../../platform/generated/organizerPermissionMap";

export type OwnerViewRole = OrganizerOwnerViewCallableResponse["role"];
export type OwnerViewCapability =
  OrganizerOwnerViewCallableResponse["capabilities"][number];

const pageCapabilities =
  Object.keys(PAGE_CAPABILITY_NEEDS) as OwnerViewCapability[];

/**
 * What one account may do in the website's view of its own page: every part
 * whose PAGE_CAPABILITY_NEEDS the organizer lets it meet. The domain and
 * tracking settings stay with the owner.
 * @param {OrganizerDocument} organizer The organizer.
 * @param {string} uid The account.
 * @return {OwnerViewCapability[]} Its parts, in the page's order.
 */
export function ownerViewCapabilitiesOf(
  organizer: OrganizerDocument,
  uid: string
): OwnerViewCapability[] {
  return pageCapabilities.filter((capability) =>
    organizerCan(organizer, uid, PAGE_CAPABILITY_NEEDS[capability]));
}

/**
 * The caller's owner-view role on this organizer, by the organizer's own
 * authority fields (the same ones every organizer command checks).
 * @param {OrganizerDocument} organizer The organizer.
 * @param {string} uid Caller.
 * @return {OwnerViewRole | null} The role, or null for anyone else.
 */
export function ownerViewRole(
  organizer: OrganizerDocument,
  uid: string
): OwnerViewRole | null {
  if (isOrganizerOwner(organizer, uid)) return "owner";
  if (isOrganizerManager(organizer, uid)) return "editor";
  return null;
}

/**
 * Throws unless the owner lets the caller use this part of the page.
 * @param {OrganizerDocument} organizer The organizer.
 * @param {string} uid Caller.
 * @param {OwnerViewCapability} capability What they are doing.
 * @return {OwnerViewRole} The caller's role.
 */
export function requireOwnerViewCapability(
  organizer: OrganizerDocument,
  uid: string,
  capability: OwnerViewCapability
): OwnerViewRole {
  const role = ownerViewRole(organizer, uid);
  if (!role) {
    throw new HttpsError("permission-denied",
      "Only this organizer's team can manage the page.");
  }
  if (!organizerCan(organizer, uid, PAGE_CAPABILITY_NEEDS[capability])) {
    throw new HttpsError("permission-denied",
      "The owner hasn't turned this on for you.");
  }
  return role;
}
