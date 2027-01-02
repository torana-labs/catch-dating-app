import assert from "node:assert/strict";
import test from "node:test";
import {AudienceTestStore} from
  "../../../domain/audience/organizerAudienceTestStore";
import type {EventAttendeeDocument, HostApplicationDetailViewDocument,
  HostContactDetailViewDocument, HostContactSummaryDocument,
  HostEventSetupViewDocument,
  HostResponseSummaryDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {reconcileAttendeeCopies, reducedCollectionPath, reducedCopiesOf} from
  "./reducedCopies";

const phone = "+919876543210";
const email = "ada@example.test";
const attendee = {eventId: "event-1", organizerId: "org-1",
  displayName: "Ada", searchName: "ada", status: "registered", partySize: 2,
  phoneE164: phone, email, revenueAmountMinor: 50000, revenueCurrency: "INR",
  revenueSource: "catch", revenueOrderReference: "order-1",
  payment: {paymentId: "payment-1"}} as unknown as EventAttendeeDocument;

function assertNoContact(value: unknown) {
  const text = JSON.stringify(value);
  assert.ok(!text.includes(phone), "a phone number was left in");
  assert.ok(!text.includes(email), "an email was left in");
}

test("a guest's copies drop the money, then the contact details", () => {
  const copies = reducedCopiesOf("eventAttendees", attendee);
  const withoutMoney = copies.get(
    reducedCollectionPath("withoutMoney", "eventAttendees"));
  assert.deepEqual(withoutMoney, {eventId: "event-1", organizerId: "org-1",
    displayName: "Ada", searchName: "ada", status: "registered", partySize: 2,
    phoneE164: phone, email});
  const namesOnly = copies.get(
    reducedCollectionPath("namesOnly", "eventAttendees"));
  assert.deepEqual(namesOnly, {...withoutMoney, phoneE164: null, email: null});
  assert.equal(copies.size, 2);
});

test("a guest saved under their number is just a guest", () => {
  const copy = reducedCopiesOf("eventAttendees", {...attendee,
    displayName: phone, searchName: phone}).get(
    reducedCollectionPath("namesOnly", "eventAttendees"));
  assert.equal(copy?.displayName, "Guest");
  assert.equal(copy?.searchName, "guest");
  assertNoContact(copy);
});

test("people, answers and applications keep names and nothing to reach " +
  "them by", () => {
  const contact = {organizerId: "org-1", contactId: "c-1", searchName: "ada",
    row: {contactId: "c-1", displayName: "Ada", phoneE164: phone, email}} as
    unknown as HostContactSummaryDocument;
  const response = {organizerId: "org-1", row: {entryId: "response:r-1",
    response: {responseId: "r-1", identity: {displayName: email, email,
      phoneE164: phone, searchName: email, origin: "typed"}},
    application: {applicationId: "a-1", applicantDisplayName: email}}} as
    unknown as HostResponseSummaryDocument;
  const answer = (questionKind: string, privacyClass: string, text: string) =>
    ({questionId: questionKind, questionKind, privacyClass,
      value: {textValue: text}});
  const application = {organizerId: "org-1", applicationId: "a-1",
    detail: {applicantDisplayName: "Ada", answers: [
      answer("phone", "organizerCustom", phone),
      answer("shortText", "contact", email),
      answer("longText", "profile", "I like tennis")],
    outreach: {phoneE164: phone, email,
      instagramUrl: "https://www.instagram.com/synthetic_demo/",
      linkedinUrl: null}}} as unknown as HostApplicationDetailViewDocument;

  const people = [...reducedCopiesOf("hostContactSummaries", contact)];
  const answers = [...reducedCopiesOf("hostResponseSummaries", response)];
  const applications = [...reducedCopiesOf("hostApplicationDetailViews",
    application)];
  for (const copies of [people, answers, applications]) {
    assert.equal(copies.length, 1);
    assertNoContact(copies);
  }
  assert.equal(people[0][1].row.displayName, "Ada");
  assert.equal(answers[0][1].row.response?.identity.displayName, "Guest");
  assert.equal(answers[0][1].row.application?.applicantDisplayName, "Guest");
  assert.deepEqual(applications[0][1].detail.answers.map((item) =>
    item.questionKind), ["longText"]);
  assert.equal(applications[0][1].detail.outreach.instagramUrl, null);
});

test("a person's page without money keeps their events", () => {
  const view = {organizerId: "org-1", contactId: "c-1",
    revenue: {coverage: "exact", amounts: [{currency: "INR",
      amountMinor: 50000}]},
    events: [{eventId: "event-1", displayName: "Supper", revenues: [
      {currency: "INR", amountMinor: 50000}]}]} as unknown as
    HostContactDetailViewDocument;
  const copy = reducedCopiesOf("hostContactDetailViews", view).get(
    reducedCollectionPath("withoutMoney", "hostContactDetailViews"));
  assert.ok(!JSON.stringify(copy).includes("50000"));
  assert.deepEqual(copy?.events.map((event) => event.displayName), ["Supper"]);
});

test("copies follow the guest, and go when the guest does", async () => {
  const store = new AudienceTestStore({
    "eventAttendees/a-1": attendee as unknown as Record<string, unknown>});
  const path = `${reducedCollectionPath("namesOnly", "eventAttendees")}/a-1`;
  await reconcileAttendeeCopies(store.asFirestore(), "a-1");
  assert.equal((store.docs[path] as {displayName: string}).displayName, "Ada");
  delete store.docs["eventAttendees/a-1"];
  await reconcileAttendeeCopies(store.asFirestore(), "a-1");
  assert.equal(store.docs[path], undefined);
});

test("an event's setup drops what it has taken and keeps the rest", () => {
  const view = {eventId: "event-1", organizerId: "org-1", facts: {
    ticketsSold: 3, grossMinor: 150000, otherSales: [
      {currency: "USD", amountMinor: 900}], arrivalMessage: {ready: true}}} as
    unknown as HostEventSetupViewDocument;
  const [copy] = reducedCopiesOf("hostEventSetupViews", view).values();
  assert.deepEqual(copy, {...view,
    facts: {ticketsSold: 3, arrivalMessage: {ready: true}}});
  const older = {...view, facts: undefined} as HostEventSetupViewDocument;
  assert.deepEqual([...reducedCopiesOf("hostEventSetupViews", older)
    .values()], [older]);
});
