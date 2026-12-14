import {strict as assert} from "node:assert";
import {describe, it} from "node:test";
import {
  applicationOutreach,
  customerApplicationAccountUid,
  customerApplicationMatches,
} from "./organizerApplications";

describe("customer-scoped application access", () => {
  const contact = {
    organizerId: "club-1", deletedAt: null, hiddenAt: null,
    identityState: "verified" as const, linkedUid: "participant-1",
  };

  it("uses an account link only for a verified customer identity", () => {
    assert.equal(customerApplicationAccountUid(contact, "club-1"),
      "participant-1");
    for (const identityState of ["unlinked", "ambiguous"] as const) {
      assert.equal(customerApplicationAccountUid({
        ...contact, identityState,
      }, "club-1"), null);
    }
  });

  it("rejects missing, foreign, merged and unavailable customers", () => {
    const timestamp = {toMillis: () => 1} as
      NonNullable<Parameters<typeof customerApplicationAccountUid>[0]>[
        "deletedAt"];
    for (const unavailable of [
      undefined,
      {...contact, organizerId: "another-club"},
      {...contact, identityState: "merged" as const},
      {...contact, deletedAt: timestamp},
      {...contact, hiddenAt: timestamp},
    ]) {
      assert.throws(() => customerApplicationAccountUid(unavailable, "club-1"),
        {code: "not-found"});
    }
  });
});

describe("organizer application safe outreach", () => {
  it("formats destinations and rejects lookalike social domains", () => {
    const answer = (
      field: "phoneNumber" | "email" | "instagramHandle" | "linkedinUrl",
      value: string
    ) => ({
      questionId: field,
      questionKey: field,
      questionLabel: field,
      questionKind: field === "phoneNumber" ? "phone" as const :
        field === "email" ? "email" as const : "url" as const,
      canonicalFieldId: field,
      privacyClass: "contact" as const,
      hostPresentation: "detailOnly" as const,
      value: {
        valueKind: "text" as const,
        textValue: value,
        numberValue: null,
        booleanValue: null,
        dateValue: null,
        optionValues: [],
        assetIds: [],
      },
    });
    const outreach = applicationOutreach([
      answer("phoneNumber", "+44 7700 900123"),
      answer("email", "Ada@Example.com"),
      answer("instagramHandle", "@ada.codes"),
      answer("linkedinUrl", "https://linkedin.com/in/ada"),
    ]);

    assert.deepEqual(outreach, {
      phoneE164: "+447700900123",
      email: "ada@example.com",
      instagramUrl: "https://www.instagram.com/ada.codes/",
      linkedinUrl: "https://linkedin.com/in/ada",
    });
    assert.equal(applicationOutreach([
      answer("linkedinUrl", "https://linkedin.com.evil.example/in/ada"),
    ]).linkedinUrl, null);
    assert.equal(applicationOutreach([
      answer("instagramHandle", "https://evilinstagram.com/ada"),
    ]).instagramUrl, null);
  });
});

describe("customer application association", () => {
  it("finds source records moved to the current contact", () => {
    assert.equal(customerApplicationMatches({
      contactId: "merged-contact", linkedUid: null,
    }, "merged-contact", null), true);
  });

  it("finds verified account applications before admission", () => {
    assert.equal(customerApplicationMatches({
      contactId: null, linkedUid: "participant-1",
    }, "customer-1", "participant-1"), true);
  });

  it("does not associate unrelated or unverified identities", () => {
    for (const linkedUid of [null, "participant-1", "other-person"]) {
      assert.equal(customerApplicationMatches({
        contactId: "other-contact", linkedUid,
      }, "customer-1", null), false);
    }
    assert.equal(customerApplicationMatches({
      contactId: null, linkedUid: "other-person",
    }, "customer-1", "participant-1"), false);
  });
});
