import type {OrganizerApplicationDocument} from
  "../../platform/generated/firestoreAdminTypes";

type Reviewed = Pick<OrganizerApplicationDocument, "reviewStatus" | "pile">;

/** Whether nobody has answered this application yet. */
export function waitsForAnswer(
  application: Pick<Reviewed, "reviewStatus">): boolean {
  return application.reviewStatus === "submitted" ||
    application.reviewStatus === "inReview";
}

/**
 * The pile the team keeps an application in while nobody has answered it, or
 * null when it is still to sort. An answered one is in no pile, whatever it
 * was sorted as before.
 * @param {object} application The application.
 * @return {string|null} Its pile.
 */
export function openApplicationPile(application: Reviewed):
  NonNullable<Reviewed["pile"]> | null {
  return waitsForAnswer(application) ? application.pile ?? null : null;
}

/** The pile as the part of a Host view to spread: nothing when to sort. */
export function applicationPileField(application: Reviewed):
  {pile?: NonNullable<Reviewed["pile"]>} {
  const pile = openApplicationPile(application);
  return pile ? {pile} : {};
}
