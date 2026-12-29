import type {EventPageData} from "../../features/events/model/eventPageModel";
import type {OrganizerPageRecord} from "../../features/organizers/model/organizerPage";
import type {DirectoryOrganizer, HostListing} from "../../features/organizers/model/types";
/**
 * The claim route and a catalog read without a path carry every public
 * organizer in brief (`directory`) and no listings.
 * An organiser route also carries its `organizerPublicPage` read model, when it
 * has one; an event route carries its page's read model (CAT-252) and, while
 * maps are on, its map (CAT-272).
 */
export interface PublicCatalog {
  listings: HostListing[]; readAt: number; directory?: DirectoryOrganizer[]; organizerPage?: OrganizerPageRecord; eventPage?: EventPageData; eventMap?: string;
  /** The organizer's own web address (`https://<hostname>`) while it is live: the one search engines should keep. */
  ownOrigin?: string;
}
