import {
  CatchButton,
  CatchField,
  CatchGroundCard,
  CatchIcon,
  CatchIndexRow,
  CatchSection,
  CatchStack,
  CatchStarInput,
  CatchText,
} from "@catch/web-ui";
import {organizerPageCopy as copy} from "../../../../content/organizerPage";
import type {OrganizerPageController} from "../../useOrganizerPageController";
import {SignInPrompt} from "../../../account/SignInSheet";

/**
 * What people say: the latest reviews, a row each, labelled Booked on Outmore
 * or Unverified, with the organizer's answer. The average is under the name,
 * so it is not said again here.
 */
export function OrganizerReviewsSection({controller}: {controller: OrganizerPageController}) {
  const {review, view} = controller;
  const {reviews} = view;
  if (!reviews.readable || (!reviews.items.length && !review)) return null;
  const unverified = reviews.items.some((item) => !item.verified);
  return (
    <CatchStack gap={12} id="reviews">
      <CatchSection title="What people say">
        {reviews.items.slice(0, 3).map((item) => (
          <CatchIndexRow
            body={item.body}
            density="roomy"
            badge={{label: item.verified ? copy.verifiedReview : copy.unverifiedReview, tone: item.verified ? "success" : "neutral"}}
            key={item.key}
            meta={item.reply ? `${item.reply.author} ${item.reply.verb} ${item.reply.text}` : undefined}
            subtitle={item.meta}
            title={item.name}
            trailing={(
              <CatchStack align="center" aria-label={item.ratingLabel} as="span" direction="row" gap={4}>
                <CatchIcon name="rating" size={16} />
                <CatchText numeric variant="label-action">{item.rating}</CatchText>
              </CatchStack>
            )}
            wrap
          />
        ))}
      </CatchSection>
      {unverified ? <CatchText as="p" tone="secondary" variant="body-small">Reviews marked Unverified weren’t booked on Outmore.</CatchText> : null}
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
