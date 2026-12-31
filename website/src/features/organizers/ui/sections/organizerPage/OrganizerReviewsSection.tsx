import {
  CatchBarIndicator,
  CatchButton,
  CatchField,
  CatchGroundCard,
  CatchSection,
  CatchStack,
  CatchStarInput,
  CatchSurface,
  CatchText,
} from "@catch/web-ui";
import {organizerPageCopy as copy} from "../../../../../content/organizerPage";
import {organizerPageHeadings as headings} from "../../../../../shared/pages/generated/publicPageLayout";
import {PublicPageReviewRow} from "../../../../reviews/ui/PublicPageReviewRow";
import type {OrganizerPageController} from "../../../controllers/useOrganizerPageController";
import {SignInPrompt} from "../../../../account/ui/SignInSheet";

/**
 * What people say: how many gave each number of stars, then the latest reviews in the event page's rows, and what
 * Unverified means when one is. The average is under the name, so it is not
 * said again here.
 */
export function OrganizerReviewsSection({controller}: {controller: OrganizerPageController}) {
  const {review, view: {reviews}} = controller;
  return (
    <CatchStack gap={12} id="reviews">
      <CatchSection dividers="none" size="lg" title={headings.reviews}>
        {reviews.stars ? (
          <CatchSurface>
            <CatchStack gap={12}>
              <CatchBarIndicator label={copy.starCounts.label} recipe="rows" rows={reviews.stars.rows} />
              <CatchText as="p" tone="secondary" variant="body-small">{reviews.stars.note}</CatchText>
            </CatchStack>
          </CatchSurface>
        ) : null}
        <CatchSection>
          {reviews.items.map((item) => <PublicPageReviewRow key={item.id} review={item} />)}
        </CatchSection>
      </CatchSection>
      {reviews.note ? <CatchText as="p" tone="secondary" variant="body-small">{reviews.note}</CatchText> : null}
      {review && !review.open ? <CatchStack align="start"><CatchButton label={copy.writeReview} onPressed={review.toggle} size="md" variant="secondary" /></CatchStack> : null}
      {review?.open ? <OrganizerReviewForm review={review} /> : null}
    </CatchStack>
  );
}

type ReviewForm = NonNullable<OrganizerPageController["review"]>;

/** Anyone's review, posted unverified (CAT-169), on an unclaimed page once an event has passed. */
function OrganizerReviewForm({review}: {review: ReviewForm}) {
  const form = copy.reviewForm;
  if (review.done) {
    const thanks = review.done === "published" ? form.done : form.pending;
    return <CatchGroundCard role="status"><CatchText as="p" variant="body">{thanks(review.name.trim())}</CatchText></CatchGroundCard>;
  }
  return (
    <CatchGroundCard>
      <CatchStack gap={12}>
      <SignInPrompt />
      <CatchStack gap={8}>
        <CatchText as="p" id="organizer-review-stars" variant="title-row">{form.starsLabel}</CatchText>
        <CatchStarInput labelledBy="organizer-review-stars" onChanged={review.setStars}
          optionLabel={(stars) => copy.ratingLabel(stars)} value={review.stars} />
      </CatchStack>
      <CatchField inputHint={form.textPlaceholder} maxLines={null} minLines={4} onChanged={review.setText}
        recipe="input" title={form.textLabel} value={review.text} />
      <CatchField autoComplete="given-name" onChanged={review.setName} recipe="input" title={form.nameLabel} value={review.name} />
      {review.error ? <CatchText as="p" role="alert" tone="danger" variant="body-small">{review.error}</CatchText> : null}
      <CatchStack align="start">
        <CatchButton label={form.submit} onPressed={review.submit} status={review.pending ? "loading" : "idle"} />
      </CatchStack>
      </CatchStack>
    </CatchGroundCard>
  );
}
