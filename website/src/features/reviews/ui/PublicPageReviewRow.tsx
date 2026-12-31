import {CatchIcon, CatchIndexRow, CatchText} from "@catch/web-ui";
import {publicPageReviewCopy as copy} from "../../../content/publicPages";

/** A guest's review as a public page shows it. */
export interface PublicPageReview {
  id: string;
  name: string;
  rating: number;
  body: string;
  /** The event it is about, where the page has several, and the month. */
  meta: string;
  /** Whoever wrote it booked here. */
  verified: boolean;
  /** The organizer's reply. */
  reply?: string;
}

/** What a published review in a page record holds. */
interface PublishedReview {
  id?: string | null;
  reviewerName: string;
  rating: number;
  comment: string;
  createdAt: string;
  verificationStatus?: string;
  ownerResponse?: {hostName: string; message: string} | null;
}

/** The record's review in a row's words, the same on the event page and the organizer's. */
export function publicPageReview(review: PublishedReview, index: number, eventTitle?: string): PublicPageReview {
  return {
    id: review.id ?? `review-${index}`,
    name: review.reviewerName,
    rating: review.rating,
    body: review.comment,
    meta: [eventTitle, monthLabel(review.createdAt)].filter(Boolean).join(" · "),
    verified: review.verificationStatus === "verified",
    ...(review.ownerResponse ? {reply: copy.reply(review.ownerResponse.hostName, review.ownerResponse.message)} : {}),
  };
}

/** One review: who, whether they booked here, the stars, what they said and the organizer's reply. */
export function PublicPageReviewRow({review}: {review: PublicPageReview}) {
  return (
    <CatchIndexRow
      badge={review.verified ? {label: copy.verified, tone: "success"} : {label: copy.unverified, tone: "neutral"}}
      body={review.body}
      density="roomy"
      meta={review.reply}
      subtitle={review.meta}
      title={review.name}
      trailing={(
        <>
          <CatchIcon label={copy.rated} name="rating" size={16} />
          <CatchText numeric variant="label-action">{review.rating}</CatchText>
        </>
      )}
      wrap
    />
  );
}

/** "Oct 2026", or nothing for a time that does not parse. */
function monthLabel(iso: string): string {
  const millis = Date.parse(iso);
  if (!Number.isFinite(millis)) return "";
  const parts = Object.fromEntries(new Intl.DateTimeFormat("en-US", {timeZone: "UTC", month: "short", year: "numeric"})
    .formatToParts(new Date(millis)).map((part) => [part.type, part.value]));
  return `${parts.month} ${parts.year}`;
}
