import {describe, expect, it} from "vitest";
import {sampleOrganizerDetails} from "../../../shared/api/sampleData";
import {
  buildOrganizerSavePayload,
  completePublishChecklist,
  diffOrganizerProfile,
  emptyOrganizerOwnerLinkDraft,
  emptyPublishChecklist,
  formFromOrganizerProfile,
  organizerOwnerLinkFieldId,
  organizerPublishingFieldIds,
  publishChecklistItems,
  type OrganizerPublishingFormState,
  updateOrganizerLaunchMarket,
  validateOrganizerPublishingForm,
} from "./organizerPublishingHelpers";

const courtsideForm: OrganizerPublishingFormState = {
  organizerId: "courtside",
  name: "Courtside",
  description: "Mumbai padel socials and community play.",
  location: "in-mh-mumbai",
  area: "Mumbai",
  tagsText: "Padel socials\nCommunity play",
  instagramHandle: "",
  phoneNumber: "",
  email: "",
  imageUrl: "",
  profileImageUrl: "",
  organizerType: "community",
  publicCategoryLabel: "Padel socials",
  cityName: "Mumbai",
  regionName: "Maharashtra",
  countryCode: "IN",
  countryName: "India",
  appVisibility: "hidden",
  publicPageSlug: "courtside",
  publicPageCitySlug: "mumbai",
  canonicalPath: "/organizers/courtside/",
  publishStatus: "draft",
  seoTitle: "",
  seoDescription: "",
  sourceConfidence: "medium",
  verificationStatus: "sourceBacked",
  headline: "",
  summary: "",
  sourceSummary: "Official source identifies Courtside in Mumbai.",
  formatsText: "Padel socials\nCommunity play",
  ownerLinks: [],
  removedNoteIds: [],
  reviewNote: "",
};

describe("organizerPublishingHelpers", () => {
  const incompletePublished = {...courtsideForm, publishStatus: "published" as const,
    description: "", area: "", sourceConfidence: "seedOnly" as const,
    verificationStatus: "unverified" as const};

  it("allows an audited ordinary correction without repairing untouched published gaps", () => {
    const edited = {...incompletePublished, instagramHandle: "courtside", reviewNote: "Corrected handle"};
    expect(validateOrganizerPublishingForm(edited, {original: incompletePublished, requireReviewNote: true}))
      .toEqual([]);
    expect(validateOrganizerPublishingForm(edited, {original: incompletePublished, publishing: true})
      .map((issue) => issue.id)).toEqual(expect.arrayContaining([
      "description", "area", "headline", "summary", "source-confidence", "verification",
    ]));
  });

  it("still rejects clearing changed required fields and invalid content or routes", () => {
    const original = {...incompletePublished, description: "Existing description", area: "Bandra"};
    const issues = validateOrganizerPublishingForm({...original, description: " ", area: "",
      email: "bad", imageUrl: "javascript:bad", canonicalPath: "/organizers/wrong/"}, {original});
    expect(issues.map((issue) => issue.id)).toEqual(expect.arrayContaining([
      "description", "area", "email-shape", "image-url", "route-slug",
    ]));
  });

  it.each(["draft", "qa", "suppressed", "removed"] as const)(
    "keeps full save requirements for a %s publication transition", (status) => {
      for (const [original, form] of [
        [incompletePublished, {...incompletePublished, publishStatus: status}],
        [{...incompletePublished, publishStatus: status}, incompletePublished],
      ]) {
        expect(validateOrganizerPublishingForm(form, {original}).map((issue) => issue.id))
          .toEqual(expect.arrayContaining(["description", "area"]));
      }
    }
  );

  it("sends only the correction and audit note, leaving provenance and publication untouched", () => {
    const organizer = {...sampleOrganizerDetails.moonmoth!, description: "", area: "",
      provenance: {...sampleOrganizerDetails.moonmoth!.provenance,
        sourceConfidence: null, verificationStatus: null}};
    const original = formFromOrganizerProfile(organizer);
    expect(buildOrganizerSavePayload(organizer, original).fields).toEqual({});
    expect(buildOrganizerSavePayload(organizer, {...original, email: "new@example.com",
      reviewNote: "  Corrected contact  "})).toEqual({
      organizerId: organizer.organizerId, reviewNote: "Corrected contact", fields: {email: "new@example.com"},
    });
  });

  it("updates the governed market projection as one choice", () => {
    const updated = updateOrganizerLaunchMarket(
      {
        ...courtsideForm,
        canonicalPath: "/organizers/mumbai/courtside/",
      },
      "in-mp-indore"
    );

    expect(updated).toMatchObject({
      location: "in-mp-indore",
      cityName: "Indore",
      regionName: "Madhya Pradesh",
      countryCode: "IN",
      countryName: "India",
      publicPageCitySlug: "indore",
      canonicalPath: "/organizers/indore/courtside/",
    });
  });

  it("turns the Courtside publish blockers into field targets", () => {
    const issues = validateOrganizerPublishingForm(
      courtsideForm,
      {publishing: true, requireReviewNote: true}
    );

    expect(issues.map((issue) => issue.id)).toEqual([
      "review-note",
      "headline",
      "summary",
      "source-confidence",
    ]);
    expect(issues.map((issue) => issue.targetId)).toEqual([
      organizerPublishingFieldIds.reviewNote,
      organizerPublishingFieldIds.headline,
      organizerPublishingFieldIds.summary,
      organizerPublishingFieldIds.sourceConfidence,
    ]);
  });

  it("starts with nothing confirmed and needs every item confirmed", () => {
    const keys = Object.keys(emptyPublishChecklist) as (keyof typeof emptyPublishChecklist)[];
    expect(publishChecklistItems.map((item) => item.key).sort()).toEqual([...keys].sort());
    expect(keys.some((key) => emptyPublishChecklist[key])).toBe(false);
    const confirmed = Object.fromEntries(keys.map((key) => [key, true])) as unknown as typeof emptyPublishChecklist;
    expect(completePublishChecklist(confirmed)).toBe(true);
    for (const key of keys) expect(completePublishChecklist({...confirmed, [key]: false})).toBe(false);
  });

  it("blocks invalid market, route, URL, and email combinations", () => {
    const issues = validateOrganizerPublishingForm({
      ...courtsideForm,
      location: "Mumbai",
      publicPageSlug: "Courtside Mumbai",
      canonicalPath: "/organizers/not-courtside/",
      imageUrl: "javascript:alert(1)",
      email: "not-an-email",
    });

    expect(issues.map((issue) => issue.id)).toEqual(expect.arrayContaining([
      "launch-market",
      "slug-shape",
      "image-url",
      "email-shape",
      "route-slug",
    ]));
    expect(issues.every((issue) =>
      issue.severity !== "blocker" || Boolean(issue.targetId)
    )).toBe(true);
  });

  it("saves the page links only when they change, as one ordered list", () => {
    const organizer = sampleOrganizerDetails.moonmoth;
    const form = formFromOrganizerProfile(organizer);
    expect(form.ownerLinks.map((link) => link.id))
      .toEqual(["diwali-run", "whatsapp"]);
    expect(buildOrganizerSavePayload(organizer, form).fields.ownerLinks)
      .toBeUndefined();
    expect(diffOrganizerProfile(organizer, form)).toEqual([]);

    const [diwali, whatsapp] = form.ownerLinks;
    const edited = {
      ...form,
      ownerLinks: [{...whatsapp, subtitle: "  ", label: " Community chat "},
        {...diwali, pinned: false, showUntil: ""}],
    };
    expect(buildOrganizerSavePayload(organizer, edited).fields.ownerLinks).toEqual([
      {...organizer.ownerLinks[1], label: "Community chat", subtitle: null},
      {...organizer.ownerLinks[0], pinned: false, showUntil: null},
    ]);
    expect(diffOrganizerProfile(organizer, edited)).toEqual([{
      field: "Page links",
      before: "Diwali night run tickets (pinned), Join the WhatsApp community",
      after: "Community chat, Diwali night run tickets",
    }]);
  });

  it("sends the notes to take off, and shows them as a change", () => {
    const organizer = sampleOrganizerDetails.moonmoth;
    const form = {...formFromOrganizerProfile(organizer), removedNoteIds: ["note-lights"]};
    expect(buildOrganizerSavePayload(organizer, form).fields).toEqual({removeNoteIds: ["note-lights"]});
    expect(diffOrganizerProfile(organizer, form)).toEqual([
      {field: "Notes on the page", before: "shown", after: "1 note removed"}]);
  });

  it("keeps each tag and format apart in the one-line fields", () => {
    const organizer = sampleOrganizerDetails.moonmoth!;
    const original = formFromOrganizerProfile(organizer);
    expect(original.formatsText).toBe(organizer.publicProfile.formats.join(", "));
    expect(diffOrganizerProfile(organizer, original)).toEqual([]);

    const payload = buildOrganizerSavePayload(organizer, {
      ...original,
      formatsText: `${original.formatsText}, Track nights`,
      tagsText: "Run club,  Run club, Community",
    });
    expect(payload.fields.tags).toEqual(["Run club", "Community"]);
    expect(payload.fields.publicProfile?.formats).toEqual([...organizer.publicProfile.formats, "Track nights"]);
  });

  it("keeps the show-until time when the form round-trips it", () => {
    const organizer = sampleOrganizerDetails.moonmoth;
    const form = formFromOrganizerProfile(organizer);
    expect(form.ownerLinks[0].showUntil).toMatch(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/u);
    expect(new Date(form.ownerLinks[0].showUntil).toISOString())
      .toBe(organizer.ownerLinks[0].showUntil);
  });

  it("asks for a label and an https address on every page link", () => {
    const issues = validateOrganizerPublishingForm({
      ...courtsideForm,
      ownerLinks: [
        {...emptyOrganizerOwnerLinkDraft(), label: "Tickets",
          url: "https://www.district.in/courtside"},
        {...emptyOrganizerOwnerLinkDraft(), url: "http://courtside.in"},
      ],
    });
    expect(issues.filter((issue) => issue.id.startsWith("owner-link"))
      .map((issue) => issue.targetId)).toEqual([
      organizerOwnerLinkFieldId(1, "label"),
      organizerOwnerLinkFieldId(1, "url"),
    ]);
  });
});
