import {BRAND} from "../../../platform/generated/brand";

/**
 * The website page where a person on the team checks a private draft, picks
 * its exact place, changes what they like and approves it (website/src/features/eventReview).
 */
export function eventReviewUrl(eventId: string): string {
  return `${BRAND.web.origin}/host/events/review/?eventId=${
    encodeURIComponent(eventId)}`;
}
