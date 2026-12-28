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

/**
 * The most each role may do in the website owner view. An editor also needs
 * the permission PAGE_CAPABILITY_NEEDS names, which the owner sets for each host:
 * - about, photos, links and review replies need "page";
 * - follower updates (createOrganizerPost) need "messages";
 * - tracking settings accept managers on the server, but the owner view
 *   keeps the domain, Pixel and GA4 settings with the owner (a stricter
 *   page, never a looser one);
 * - an analyst reads insights only. No team command grants it yet; the
 *   role is reserved so the page and contract are ready when one does.
 */
export const ownerViewCapabilities: Record<OwnerViewRole,
  readonly OwnerViewCapability[]> = {
    owner: ["insights", "links", "about", "photos", "reviews",
      "messageFollowers", "settings", "openInHost"],
    editor: ["insights", "links", "about", "photos", "reviews", "messageFollowers",
      "openInHost"],
    analyst: ["insights", "openInHost"],
  };

/**
 * The caller's owner-view role on this organiser, by the organiser's own
 * authority fields (the same ones every organiser command checks).
 * @param {OrganizerDocument} organizer The organiser.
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
 * Throws unless the caller's role grants the capability.
 * @param {OrganizerDocument} organizer The organiser.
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
      "Only this organiser's team can manage the page.");
  }
  if (!ownerViewCapabilities[role].includes(capability) ||
      !organizerCan(organizer, uid, PAGE_CAPABILITY_NEEDS[capability])) {
    throw new HttpsError("permission-denied",
      "Your role on this page cannot do that.");
  }
  return role;
}
