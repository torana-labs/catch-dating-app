import {brand} from "@catch/brand";
import {CatchRoot} from "@catch/web-ui";
import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {publicPageReview, PublicPageReviewRow} from "./PublicPageReviewRow";

afterEach(cleanup);

const review = {
  id: null, reviewerName: "Riya S.", rating: 5, comment: "Clear routes and a warm welcome.",
  createdAt: "2026-10-04T10:00:00.000Z", verificationStatus: "verified",
  ownerResponse: {hostName: "Kabir", message: "See you Sunday."},
};

describe("PublicPageReviewRow", () => {
  it("says who, that they booked here, the event and month, the stars and the reply", () => {
    render(<CatchRoot><PublicPageReviewRow review={publicPageReview(review, 2, "Sunday Social Run")} /></CatchRoot>);
    for (const text of ["Riya S.", `Booked on ${brand.name}`, "Sunday Social Run · Oct 2026", review.comment, "5", "Kabir replied: See you Sunday."]) {
      expect(screen.getByText(text), text).toBeTruthy();
    }
    expect(screen.getByRole("img", {name: "Rated"})).toBeTruthy();
  });

  it("marks a review that was not booked here, and leaves out what it does not know", () => {
    const item = publicPageReview({...review, verificationStatus: "unverified", createdAt: "soon", ownerResponse: null}, 2);
    expect(item).toEqual({id: "review-2", name: "Riya S.", rating: 5, body: review.comment, meta: "", verified: false});
    render(<CatchRoot><PublicPageReviewRow review={item} /></CatchRoot>);
    expect(screen.getByText("Unverified")).toBeTruthy();
  });
});
