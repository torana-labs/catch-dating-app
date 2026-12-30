"use strict";

// Hosts setting events up, and guests booking, paying and being let in.

const {createHash} = require("node:crypto");
const {ORGANIZER, newId} = require("./common.cjs");

const at = {organizerId: ORGANIZER};
const PLACE = {name: "Sample Hall", address: "1 Sample Street", latitude: 22.7, longitude: 75.8};
const CITY = {cityId: "in-mp-indore", marketId: "in-mp-indore"};
const HARBOR = {name: "Sample Harbor Room", address: "1 Sample Quay", latitude: -33.87, longitude: 151.21};
const FORMAT = {version: 1, activityKind: "dinner", interactionModel: "seatedTable"};
const same = (names) => Object.fromEntries(names.split(" ").map((name) => [name, {mode: "inherit"}]));
const INTENTS = same("usualDurationMinutes preferredVenueId offerValidityMinutes collectionPreference currency offerMessageTemplate paymentInstructions paymentLink admissionPreset expectedAmountMinor");

const PICTURE = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==", "base64");

const set = (value) => ({mode: "set", value});
const longId = (what) => `${newId(what)}-000000000000`.slice(0, 40);

/** A published application form for an event, with a file question. */
async function openForm({step}, eventId, changes = {}, touch = () => {}) {
  const target = eventId ? {defaultTargetKind: "event", defaultTargetId: eventId} : {defaultTargetKind: "organizer", defaultTargetId: null};
  const {form, definition} = await step("createOrganizerForm", "owner", {...at, templateId: "event-application", requestId: newId("form"), title: "Join us", ...target});
  const {formId, publicFormId} = form;
  const [{questions}] = definition.sections;
  const file = {...structuredClone(questions[2]), questionId: "question_storyfile", key: "photo", label: "A photo", kind: "file", required: false};
  Object.assign(file.validation, {maxLength: null, maxFileCount: 1, maxFileSizeBytes: 1000000, allowedMimeTypes: ["image/png"]});
  questions.push(file);
  Object.assign(definition, changes);
  touch(questions);
  const drafted = await step("updateOrganizerFormDraft", "owner", {...at, formId, expectedRevision: form.draftRevision, definition});
  await step("publishOrganizerForm", "owner", {...at, formId, expectedRevision: drafted.form.draftRevision});
  return {formId, publicFormId, questions, file};
}

/** The guest answers it, photo included. */
async function answerForm(t, form, choices) {
  const {on, assetId, revision} = await fillForm(t, form, choices);
  const sent = await t.step("submitOrganizerFormResponse", "guest", {...on, expectedRevision: revision, requestId: longId("submit")});
  return {...sent, assetId};
}

/** The guest fills a form in, short of sending it. */
async function fillForm({step, db, upload}, {publicFormId, questions, file}, choices = {}) {
  const draft = await step("beginOrganizerFormResponse", "guest", {publicFormId, sourceToken: null, requestId: longId("begin")});
  const on = {draftId: draft.draftId, draftToken: draft.draftToken ?? null};
  const sha256 = createHash("sha256").update(PICTURE).digest("hex");
  const intent = await step("createOrganizerFormAssetIntent", "guest", {...on, questionId: file.questionId, requestId: newId("photo"), originalFileName: "me.png",
    contentType: "image/png", sizeBytes: PICTURE.length, sha256});
  const {storagePath} = (await db.doc(`organizerFormAssets/${intent.assetId}`).get()).data();
  upload(storagePath, {bytes: PICTURE, contentType: "image/png", metadata: {sha256, "asset-id": intent.assetId}});
  await step("finalizeOrganizerFormAsset", "guest", {...on, assetId: intent.assetId, uploadToken: intent.uploadToken});
  const [name, phone, why] = questions;
  const saved = await step("saveOrganizerFormResponseDraft", "guest", {...on, expectedRevision: draft.revision, consentAccepted: true, ...choices,
    answers: {[name.questionId]: "Sample Guest", [phone.questionId]: "+919800000001", [why.questionId]: "To meet people", [file.questionId]: [intent.assetId]}});
  return {on, assetId: intent.assetId, revision: saved.revision};
}

/** The guest applies to an event, and the host accepts. */
async function applied(t, eventId) {
  const {step, db} = t;
  const form = await openForm(t, eventId);
  const answer = await answerForm(t, form);
  const {responseId} = answer;
  const convert = async (kind) => (await step("convertOrganizerFormResponse", "owner", {...at, responseId, kind, eventId: null, overrides: {}, requestId: newId("convert")})).resultId;
  const contactId = await convert("crmContact"), applicationId = await convert("application");
  const {revision} = (await db.doc(`organizerApplications/${applicationId}`).get()).data();
  await step("reviewOrganizerApplication", "owner", {...at, applicationId, expectedRevision: revision, reviewStatus: "approved", reviewNote: null});
  return {...form, ...answer, contactId, applicationId};
}

/** Someone old enough to book. */
async function adult({db, put, stamp, PEOPLE}, person) {
  const at = `users/${PEOPLE[person]}`;
  await put(at, {...(await db.doc(at).get()).data(), dateOfBirth: stamp(new Date("1996-04-12T00:00:00Z"))});
}

/** The team opens payments, and the organizer has connected its account. */
async function takesPayments(t) {
  const route = {route: "razorpayOAuth", mode: "test", currency: "INR", merchantCountry: "IN"};
  await t.step("managePaymentRoutingPolicy", "staff", {action: "replace", organizerId: ORGANIZER, expectedRevision: 0, formFee: route, eventAdmission: route, hostMembership: route});
  const id = `rpc_${"a1".repeat(16)}`;
  const account = {organizerId: ORGANIZER, connectionId: id, accountId: "acc_SampleStory0001", mode: "test"};
  const publicToken = "rzp_test_oauth_Sample0001", webhookSecret = "s".repeat(40);
  const secrets = t.providers.openSecrets({
    FORM_RAZORPAY_PARTNER_CONFIG: {schema: "catch.form-razorpay-partner/v2", clientId: "sample-client", clientSecret: "sample-client-key", mode: "test", credentialSecretId: "SAMPLE_CREDENTIALS", webhookSecret},
    SAMPLE_CREDENTIALS: {schema: "catch.organizer-razorpay/v1", ...account, webhookSecret, token: {accountId: account.accountId, accessToken: "sample-access", refreshToken: "sample-refresh", publicToken, expiresAt: t.now.getTime() + 30 * 86400000}}});
  await t.without("organizerPaymentConnections");
  const then = t.stamp(t.now);
  await t.put(`organizerPaymentConnections/${id}`, {organizerId: ORGANIZER, provider: "razorpay", connection: "oauth", mode: "test", status: "ready", accountId: "acc_SampleStory0001", publicToken,
    secretVersionResource: secrets.version("SAMPLE_CREDENTIALS"), tokenExpiresAt: t.stamp(new Date(t.now.getTime() + 30 * 86400000)), webhookId: "webhookStory00001", webhookUrl: "https://example.com/page", webhookVerifiedAt: then,
    connectedByUid: t.PEOPLE.owner, revision: 1, refreshLeaseUntil: null, createdAt: then, updatedAt: then, disconnectedAt: null, lastErrorCode: null});
  const razorpay = t.providers.openRazorpay({accountId: account.accountId, webhookSecret});
  return {connectionId: id, razorpay};
}

/** A form that asks to message the guest and fills in their profile; the guest says yes to both. */
async function saidYes(t) {
  const {step} = t;
  const form = await openForm(t, null, {messagingConsent: {organizerWhatsapp: false, catchWhatsapp: false, organizerOperationsWhatsapp: true, organizerMarketingWhatsapp: true, catchMarketingWhatsapp: false}}, ([name, , , file]) => {
    name.answerDestination = "catchProfile";
    Object.assign(file, {answerDestination: "organizerCard"});
  });
  const answer = await answerForm(t, form, {messagingChoices: {termsVersion: "form-whatsapp-v2", organizerWhatsapp: false, catchWhatsapp: false, organizerOperationsWhatsapp: true, organizerMarketingWhatsapp: true, catchMarketingWhatsapp: false}});
  await step("promoteFormCommunicationIntent", "guest", {responseId: answer.responseId, withdrawalToken: null, requestId: newId("promote")});
  return {...form, ...answer};
}

/** The guest follows an invitation, registers and asks for news. */
async function registers(t, ahead) {
  const {step} = t;
  await adult(t, "guest");
  const eventId = await openEvent(t, {ahead});
  await step("configureEventRegistration", "owner", {...at, eventId, requestId: newId("register"), expectedRegistrationRevision: 0, mode: "free"});
  const {inviteToken} = await step("createEventInviteLink", "owner", {eventId, label: "Friends"});
  await step("resolveEventInviteLanding", "nobody", {inviteToken, sessionId: longId("visit")});
  await step("registerPublicEvent", "guest", {eventId, displayName: "Sample Guest", inviteToken, organizerUpdates: {whatsapp: true, sms: false, termsVersion: "organizer-updates-v1"}});
}

/** The organizer works from Sydney, where cards go through Stripe. */
async function worksFromSydney(t) {
  const made = t.db.doc(`organizers/${ORGANIZER}`), id = `${ORGANIZER}_stripe_test`, then = t.stamp(t.now);
  await t.put(made.path, {...(await made.get()).data(), location: "au-nsw-sydney", locationCityId: "au-nsw-sydney", locationMarketId: "au-nsw-sydney"});
  const route = {route: "stripeConnectDirect", mode: "test", currency: "AUD", merchantCountry: "AU"};
  await t.step("managePaymentRoutingPolicy", "staff", {action: "replace", organizerId: null, countryIsoCode: "AU", expectedRevision: 0, formFee: route, eventAdmission: route});
  await t.put(`organizerPaymentConnections/${id}`, {organizerId: ORGANIZER, provider: "stripe", connection: "hostedOnboarding", mode: "test", status: "ready", accountId: "acct_SampleStory0001", publicToken: null, secretVersionResource: null,
    tokenExpiresAt: null, webhookId: null, webhookUrl: null, webhookVerifiedAt: null, connectedByUid: t.PEOPLE.owner, revision: 1, refreshLeaseUntil: null, createdAt: then, updatedAt: then, disconnectedAt: null, lastErrorCode: null,
    onboarding: {country: "AU", defaultCurrency: "AUD", chargesEnabled: true, payoutsEnabled: true, detailsSubmitted: true, status: "complete", disabledReason: null, requirementsCurrentlyDue: [], requirementsPastDue: [],
      requirementsPendingVerification: [], razorpayProductId: null, lastProviderEventId: null}});
  return t.providers.openStripe();
}

/** The session a payment was sent to Stripe with. */
const sessionOf = async ({db}, paymentId) => (await db.doc(`guestPayments/${paymentId}`).get()).data().providerOrderId;

/** An accepted guest's offer, up to the link the host shares. */
async function offered(t, {ahead, priceInPaise, collection}) {
  const {step, now} = t;
  const eventId = await openEvent(t, {ahead, priceInPaise});
  const on = {...at, eventId};
  const {contactId, applicationId, responseId} = await applied(t, eventId);
  const settings = {...on, requestId: newId("settings"), expectedPreferencesRevision: 0, expectedEventSourceRevision: 1, reviewedDefaultsHash: (await defaults(t, ORGANIZER)).preferencesHash,
    intents: {...INTENTS, collectionPreference: collection ? set(collection) : {mode: "clear"}, offerValidityMinutes: set(1440), expectedAmountMinor: set(priceInPaise)}};
  const review = await step("previewEventOfferPreferences", "owner", {...settings, countExistingOffers: true});
  if (review.existingOffers.offered !== 0) throw new Error("a review counts offers no one has");
  await step("configureEventOfferPreferences", "owner", settings);
  const who = {...on, contactId, applicationId, sourceKind: "application"};
  const offers = {...on, mode: "draft", rows: [{...who, expiresAtMillis: now.getTime() + 20 * 3600000, organizerPaymentLink: null}]};
  const {planDigest} = await step("previewEventOffers", "owner", offers);
  const {results: [draft]} = await step("commitEventOffers", "owner", {...offers, planDigest, requestId: newId("offers")});
  const {offer} = await step("mutateEventOffer", "owner", {row: who, action: {kind: "offer", requestId: newId("offer"), expectedRevision: draft.revision, expectedGeneration: draft.generation}});
  const handoff = await step("prepareEventOfferHandoff", "owner", {...on, contactId, expectedOfferRevision: offer.revision, expectedGeneration: offer.generation});
  return {on, who, contactId, responseId, offer, token: /\/offer#([\w-]+)/u.exec(handoff.editableText)?.[1]};
}

/** What the Host app shows as an organizer's usual settings. */
async function defaults({db, lib}, organizerId) {
  const [organizer, saved] = await Promise.all([db.doc(`organizers/${organizerId}`).get(), db.doc(`organizerEventSetupDefaults/${organizerId}`).get()]);
  return lib("domain/formats/eventSetupDefaults/service.js").projectManagerEventSetupDefaults(organizerId, organizer.data(), saved.data(),
    lib("domain/formats/eventSetupDefaults/dependencies.js").eventSetupDefaultsDependencies(db));
}

/** The first page of a new event, on a day [ahead] days from now. */
const basics = ({days}, ahead, name = "Board games night") => ({name, city: {mode: "set", value: CITY}, localDate: days(ahead).slice(0, 10), localStartTime: "19:00",
  timezone: {mode: "set", value: "Asia/Kolkata"}});

/** An event made the short way, already published. */
async function openEvent({step, now}, {ahead, place = PLACE, name = "Open evening", priceInPaise = 0, capacityLimit = 20, ...rest}) {
  const startTimeMillis = Math.floor(now.getTime() / 3600000) * 3600000 + ahead * 86400000;
  const {eventId} = await step("createEvent", "owner", {...at, name, startTimeMillis, endTimeMillis: startTimeMillis + 2 * 3600000, meetingPoint: place.name, meetingLocation: place,
    startingPointLat: place.latitude, startingPointLng: place.longitude, distanceKm: 0, pace: "easy", capacityLimit, description: "Come as you are.", priceInPaise, ...rest});
  return eventId;
}

module.exports = {
  "a new organizer sets an event up in private, then publishes it": async (t) => {
    const {step} = t, me = "stranger";
    const {organizerId} = await step("createOrganizer", me, {name: "Sample Board Games", description: "Weekly board games for anyone.", location: "in-mp-indore", area: "Old Town", organizerType: "community", signupSource: "friendOrHost"});
    const own = {organizerId};
    const made = t.db.doc(`organizers/${organizerId}`);
    // The team made its page visible.
    await t.put(made.path, {...(await made.get()).data(), appVisibility: "discoverable"});
    const usual = await defaults(t, organizerId);
    await step("updateOrganizerEventSetupDefaults", me, {...own, requestId: newId("usual"), expectedRevision: usual.preferencesRevision, reviewedDefaultsHash: usual.reviewedDefaultsHash,
      changes: {timezone: set("Asia/Kolkata"), usualDurationMinutes: set(120), offerValidityMinutes: set(1440), currency: set("INR"), collectionPreference: set("manualInstructions"), paymentInstructions: set("Pay at the desk."),
        bookingMode: set("anyone"), waitlistEnabled: set(true)}});
    const reviewed = await defaults(t, organizerId);
    const {eventId, setupRevision} = await step("createPrivateEventSetup", me, {...own, requestId: newId("event"), basics: {...basics(t, 12), ...same("city timezone"), reviewedDefaultsHash: reviewed.basicsReviewedHash}});
    const on = {...own, eventId};
    const renamed = await step("updatePrivateEventBasics", me, {...on, requestId: newId("basics"), expectedSetupRevision: setupRevision, basics: basics(t, 13, "Board games and tea")});
    const detailed = await step("updatePrivateEventDetails", me, {...on, requestId: newId("details"), expectedSetupRevision: renamed.setupRevision, reviewedDefaultsHash: reviewed.preferencesHash,
      details: {...same("durationMinutes"), venue: set(PLACE), description: "Bring a game.", eventFormat: set(FORMAT), itinerary: [], planVisibleToGuests: true,
        admissionTerms: {capacityLimit: 12, priceInPaise: 50000, currency: "INR", cancellationPolicyId: "standard"}}});
    const preferred = await step("updatePrivateEventPreferences", me, {...on, requestId: newId("prefs"), expectedSetupRevision: detailed.setupRevision, expectedPreferencesRevision: 0,
      reviewedDefaultsHash: reviewed.preferencesHash, intents: {...INTENTS, expectedAmountMinor: set(50000)}});
    await step("setEventPublication", me, {...on, requestId: newId("publish"), expectedSetupRevision: preferred.setupRevision, publicationState: "published"});
    const first = basics(t, 20);
    const weekday = "sunday monday tuesday wednesday thursday friday saturday".split(" ")[new Date(first.localDate).getUTCDay()];
    await step("createPrivateEventSeries", me, {...own, requestId: newId("series"), sourceEventId: eventId, template: first, cadence: {kind: "weekly", weekday, count: 3}});
  },
  "a published event is changed, then deleted unused": async (t) => {
    const {step} = t;
    const eventId = await openEvent(t, {ahead: 9});
    await step("updateEvent", "host", {eventId, expectedSetupRevision: 1, fields: {name: "Open evening, again", description: "Doors at seven.", capacityLimit: 25}});
    await step("deleteEvent", "owner", {eventId});
  },
  "an accepted guest is asked to pay the organizer directly": async (t) => {
    const {on, contactId, offer} = await offered(t, {ahead: 10, priceInPaise: 50000, collection: "manualInstructions"});
    await t.step("sendEventOfferPaymentRequest", "owner", {...on, contactId, expectedOfferRevision: offer.revision, expectedGeneration: offer.generation});
  },
  "an accepted guest pays in the checkout": async (t) => {
    const {step} = t;
    const {connectionId, razorpay} = await takesPayments(t);
    const {token} = await offered(t, {ahead: 11, priceInPaise: 50000, collection: "catchCheckout"});
    const {grant} = await step("manageEventOfferCheckout", "guest", {action: "claim", token});
    const {payment: {paymentId}} = await step("manageEventOfferCheckout", "guest", {action: "prepare", grantId: grant.grantId, requestId: newId("pay"), cancellationPolicy: {refundDeadlineMillis: grant.cancellationPolicy.refundDeadlineMillis, eventStartsAtMillis: grant.cancellationPolicy.eventStartsAtMillis}});
    const {providerOrderId} = (await t.db.doc(`guestPayments/${paymentId}`).get()).data();
    const {webhook} = razorpay.pay(providerOrderId);
    const told = await t.page("organizerFormPaymentWebhook", {method: "POST", path: "/", query: {connectionId}, ...webhook});
    t.check(told.status === 200, "Razorpay is told its message was not kept");
    const paid = await step("manageEventOfferCheckout", "guest", {action: "status", paymentId, callback: null});
    t.check(paid.payment.status === "admitted", `the guest has paid, and the payment is ${paid.payment.status}`);
    await step("manageEventOfferCheckout", "guest", {action: "cancelAdmission", paymentId, expectedRefundAmountPaise: 50000});
    await t.later(10, "reconcileOrganizerEventOfferPayments");
    const back = await step("manageEventOfferCheckout", "guest", {action: "status", paymentId, callback: null});
    t.check(back.payment.status === "refunded", `the guest cancelled in time, and the payment is ${back.payment.status}`);
    t.check(razorpay.refunds().length === 1, `the guest cancelled in time and has ${razorpay.refunds().length} refunds`);
  },
  "an accepted guest takes a free place": async (t) => {
    const {step} = t;
    const {token} = await offered(t, {ahead: 12, priceInPaise: 0, collection: null});
    const {grant} = await step("manageEventOfferCheckout", "guest", {action: "claim", token});
    await step("manageEventOfferCheckout", "guest", {action: "acceptFree", grantId: grant.grantId, requestId: newId("free"), ...grant.freeAdmission});
  },
  "a free event fills up, and its tickets are read at the door": async (t) => {
    const {step} = t;
    await adult(t, "guest"), await adult(t, "stranger");
    const eventId = await openEvent(t, {ahead: 13, capacityLimit: 1});
    await step("signUpForFreeEvent", "guest", {eventId});
    await step("joinEventWaitlist", "stranger", {eventId});
    const keyName = "EVENT_ASSISTANCE_GUEST_KEY_VERSION";
    const keys = t.providers.openSecrets({EVENT_ASSISTANCE_GUEST_KEYS: {schema: "catch.event-assistance-guest-keys/v1", currentKeyId: "sample", keys: [{keyId: "sample", key: Buffer.alloc(32, 7).toString("base64url")}]}});
    process.env[keyName] = keys.version("EVENT_ASSISTANCE_GUEST_KEYS");
    try {
      const {ticketCode} = await step("getEventTicketCode", "guest", {eventId});
      await step("resolveEventTicketCode", "owner", {eventId, ticketCode});
    } finally {
      delete process.env[keyName];
    }
  },
  "a guest follows an invitation and registers": async (t) => await registers(t, 14),
  "a prospective host books a walkthrough, then moves it": async (t) => {
    const {step} = t;
    await t.without("walkthroughAvailability");
    const {days} = await step("getWalkthroughSlots", "nobody", {});
    const [first, second] = days.flatMap((day) => day.slots);
    const manageToken = "m".repeat(43);
    const {bookingId} = await step("bookWalkthrough", "stranger", {requestId: longId("walk"), slotStartAt: first.startAt, manageToken, consent: {purpose: "leadFollowUp", version: "2026-12-24"}, sourcePage: "/start/", entry: "start"});
    await step("manageWalkthroughBooking", "nobody", {bookingId, action: "reschedule", manageToken, slotStartAt: second.startAt});
  },
  "an applicant follows the answer and joins the community": async (t) => {
    const {step, db} = t;
    const eventId = await openEvent(t, {ahead: 15});
    await applied(t, eventId);
    const mine = {eventId, expectedUid: t.PEOPLE.guest};
    const {revision} = await step("manageEventApprovalNotifications", "guest", {...mine, action: "get"});
    await step("manageEventApprovalNotifications", "guest", {...mine, action: "save", expectedRevision: revision, choices: {phoneUpdates: true, emailUpdates: false}, termsVersion: "event-approval-v1"});
    const {applicationId} = await applied(t, null);
    await t.without("organizerCommunityMemberships");
    const application = (await db.doc(`organizerApplications/${applicationId}`).get()).data();
    await step("decideOrganizerCommunityMembership", "owner", {...at, uid: t.PEOPLE.guest, requestId: newId("member"), action: "grant", expectedRevision: 0, applicationId, expectedApplicationRevision: application.revision, reason: "A regular"});
  },
  "an accepted guest is let in once the organizer has the money": async (t) => {
    const {step} = t;
    const {on, who, contactId, responseId, offer} = await offered(t, {ahead: 16, priceInPaise: 50000, collection: "manualInstructions"});
    const now = ({revision, generation}) => ({expectedRevision: revision, expectedGeneration: generation});
    const shown = await step("mutateEventOffer", "owner", {row: who, action: {kind: "recordEvidence", requestId: newId("proof"), ...now(offer), evidenceReference: "Transfer 1234"}});
    await step("mutateEventOffer", "owner", {row: who, action: {kind: "reconcileEvidence", requestId: newId("paid"), ...now(shown.offer), decision: "hostAttestedReceived", reviewNote: "Seen in the account", bankReceiptChecked: true}});
    const guest = {...on, contactId, responseId, offerId: offer.offerId};
    const seen = await step("previewOrganizerFormAdmission", "owner", guest);
    await step("commitOrganizerFormAdmission", "owner", {...guest, expectedOfferRevision: seen.expectedOfferRevision, expectedOfferGeneration: seen.expectedOfferGeneration, expectedLedgerRevision: seen.expectedLedgerRevision, requestId: newId("admit")});
  },
  "a guest pays for two places on the website": async (t) => {
    const {step} = t;
    await adult(t, "guest");
    const stripe = await worksFromSydney(t);
    const eventId = await openEvent(t, {ahead: 17, place: HARBOR, priceInPaise: 5000, currency: "AUD"});
    await step("configureEventRegistration", "owner", {...at, eventId, requestId: newId("register"), expectedRegistrationRevision: 0, mode: "paid"});
    const {quote} = await step("managePublicEventCheckout", "guest", {action: "quote", eventId, placeCount: 2});
    const {payment: {paymentId}} = await step("managePublicEventCheckout", "guest", {action: "prepare", eventId, requestId: newId("pay"), displayName: "Sample Guest", guestNames: ["Sample Friend"], reviewedQuote: quote, inviteToken: null});
    const now = {action: "status", paymentId, callback: null};
    const waiting = await step("managePublicEventCheckout", "guest", now);
    t.check(!waiting.admission, "a guest who hasn't paid has a place");
    stripe.pay(await sessionOf(t, paymentId));
    const paid = await step("managePublicEventCheckout", "guest", now);
    t.check(paid.admission, `the guest has paid and has no place (${paid.payment?.status})`);
    await step("managePublicEventCheckout", "guest", {action: "cancelAdmission", paymentId, expectedRefundAmountPaise: quote.amountPaise});
    await t.later(10, "reconcilePublicEventPayments");
    const back = await step("managePublicEventCheckout", "guest", now);
    t.check(back.payment.status === "refunded", `the guest cancelled in time, and the payment is ${back.payment.status}`);
    t.check(stripe.refunds().length === 1, `the guest cancelled in time and has ${stripe.refunds().length} refunds`);
  },
  "a guest pays for a place in the app": async (t) => {
    await adult(t, "guest");
    await worksFromSydney(t);
    const eventId = await openEvent(t, {ahead: 18, place: HARBOR, priceInPaise: 5000, currency: "AUD"});
    await t.step("createStripeCheckoutSession", "guest", {eventId});
  },
  "a form with a fee is filled in and paid": async (t) => {
    const {step} = t;
    const stripe = await worksFromSydney(t);
    const form = await openForm(t, null, {payment: {connectionId: null, amountPaise: 5000, currency: "AUD", description: "Application fee", refundPolicy: "Refunded if you are not accepted."}});
    const {on, revision} = await fillForm(t, form);
    await step("prepareOrganizerFormPayment", "guest", {...on, expectedRevision: revision, requestId: longId("fee")});
    const {payment} = await step("findOrganizerFormPayment", "guest", {publicFormId: form.publicFormId});
    stripe.pay(await sessionOf(t, payment.paymentId));
    const paid = await step("getOrganizerFormPayment", "guest", {paymentId: payment.paymentId, callback: null});
    t.check(paid.status === "submitted", `the guest has paid, and the form is ${paid.status}`);
  },
  "an organizer connects how it is paid": async (t) => {
    const {step} = t;
    const stripe = t.providers.openStripe();
    const {accountId} = await step("createStripeHostOnboardingLink", "owner", {...at, country: "AU", defaultCurrency: "AUD"});
    const standing = async () => (await step("refreshStripeHostPaymentAccount", "owner", at)).connection.onboarding;
    const before = await standing();
    t.check(before.status === "pending" && before.requirementsCurrentlyDue.length === 1 && !before.detailsSubmitted, `Stripe still asks for a detail, and the account reads ${JSON.stringify(before)}`);
    t.check(before.defaultCurrency === "AUD", `an Australian organizer is paid in ${before.defaultCurrency}`);
    stripe.finish(accountId);
    const after = await standing();
    t.check(after.status === "complete", `Stripe has all it asked for, and the account reads ${JSON.stringify(after)}`);
    t.providers.openSecrets({ORGANIZER_KHALTI_KEYS: "none yet"});
    t.providers.openKhalti("wrong-key-0001");
    const {connections: [khalti]} = await step("manageOrganizerKhaltiConnection", "owner", {...at, action: "connect", connectionId: null, secretKey: "sample-key-0001"});
    t.check(khalti.status === "ready", `Khalti took the key, and the connection is ${khalti.status}`);
    const again = {...at, connectionId: khalti.connectionId, secretKey: null};
    t.providers.openKhalti("sample-key-0001");
    const checked = await step("manageOrganizerKhaltiConnection", "owner", {...again, action: "check"});
    t.check(checked.connections[0].status === "needsAttention", "Khalti stopped taking the key, and nobody is told");
    await step("manageOrganizerKhaltiConnection", "owner", {...again, action: "disconnect"});
  },
  "an organizer signs in to Razorpay, and later leaves it": async (t) => {
    const {step} = t;
    await t.without("organizerPaymentConnections");
    t.providers.openSecrets({ORGANIZER_CREDENTIALS: "none yet",
      FORM_RAZORPAY_PARTNER_CONFIG: {schema: "catch.form-razorpay-partner/v2", clientId: "sample-client", clientSecret: "sample-client-key", mode: "test", credentialSecretId: "ORGANIZER_CREDENTIALS", webhookSecret: "s".repeat(40)}});
    t.providers.openRazorpaySignIn("acc_SampleStory0002");
    const begun = await step("manageOrganizerFormPaymentConnection", "owner", {...at, action: "begin", connectionId: null});
    const link = JSON.stringify(begun).match(/https:\/\/auth\.razorpay\.com[^"]+/u)[0];
    const back = {method: "GET", path: "/", query: {state: new URL(link).searchParams.get("state"), code: "sample-code"}};
    const page = await t.page("organizerFormPaymentOauthCallback", back);
    t.check(page.status === 200, `they signed in, and the page says: ${page.body}`);
    const now = async () => (await step("manageOrganizerFormPaymentConnection", "owner", {...at, action: "list", connectionId: null})).connections[0];
    const {connectionId, status} = await now();
    t.check(status === "ready", `they signed in, and the connection is ${status}`);
    await step("manageOrganizerFormPaymentConnection", "owner", {...at, action: "refresh", connectionId});
    await step("manageOrganizerFormPaymentConnection", "owner", {...at, action: "disconnect", connectionId});
    t.check((await now()).status === "disconnected", "they left, and guests can still pay them");
    const late = await t.page("organizerFormPaymentOauthCallback", back);
    t.check(late.status === 400, "a used sign-in link connects the account again");
  },
  "an organizer gives its bank details, and Razorpay opens an account": async (t) => {
    const {step} = t;
    await t.without("organizerPaymentConnections");
    const razorpay = t.providers.openRazorpayRoute();
    const person = {email: "accounts@example.com", phone: "+919800000009"};
    await step("createRazorpayHostPaymentAccount", "owner", {...at, legalBusinessName: "Sample Events", businessType: "proprietorship", contactName: "Sample Owner", ...person, businessModel: "Small ticketed events for adults", businessPan: "ABCDE1234F",
      bankAccountNumber: "123456789012", ifscCode: "HDFC0000001", beneficiaryName: "Sample Events", stakeholderName: "Sample Owner", stakeholderEmail: person.email, stakeholderPhone: person.phone, stakeholderPan: "ABCDE1234F",
      stakeholderOwnershipPercent: 100, stakeholderIsDirector: false, stakeholderIsExecutive: true, termsAccepted: true});
    t.check(razorpay.stakeholders() === 1, `one owner was sent, and Razorpay has ${razorpay.stakeholders()}`);
    const standing = async () => (await step("refreshRazorpayHostPaymentAccount", "owner", at)).connection.onboarding.status;
    t.check(await standing() === "pending", "Razorpay is still checking, and the account reads as ready");
    razorpay.activate();
    t.check(await standing() === "complete", "Razorpay said yes, and the account does not read as ready");
  },
  "a host looks a place up, and a guest searches": async (t) => {
    const {step} = t;
    t.providers.openGooglePlaces();
    const {predictions, places} = await step("placesAutocomplete", "owner", {input: "Sample Hall"});
    const [found] = predictions ?? places;
    await step("placeDetails", "owner", {placeId: found.placeId});
    process.env.ALGOLIA_APPLICATION_ID = "sampleapp";
    try {
      t.providers.openAlgolia("sampleapp");
      await step("exploreSearch", "guest", {query: "social"});
    } finally {
      delete process.env.ALGOLIA_APPLICATION_ID;
    }
  },
  "a guest reviews what a form says about them and keeps it": async (t) => {
    const {step, db, PEOPLE} = t;
    const {responseId, questions: [name], file, assetId} = await saidYes(t);
    await step("getParticipantFormPhoto", "guest", {responseId, questionId: file.questionId, assetId});
    const user = (await db.doc(`users/${PEOPLE.guest}`).get()).data();
    await step("claimParticipantFormProfile", "guest", {responseId, expectedProfileRevision: user.profileRevision ?? 0, requestId: longId("claim"), termsVersion: "form-profile-claim-v1", selectedQuestionIds: [name.questionId, file.questionId],
      profile: {displayName: "Sample Guest", gender: user.gender, dateOfBirth: "1996-04-12"}, expectedIntakeRevision: 0});
  },
  "someone starts a paid membership, and leaves it": async (t) => {
    const {step, db, now} = t;
    const {connectionId, razorpay} = await takesPayments(t);
    const {terms} = (await db.collection("commercialTerms").limit(1).get()).docs[0].data();
    await step("manageCommercialTerms", "staff", {action: "replace", organizerId: null, expectedRevision: 0, terms, reason: "First terms"});
    const payment = {provider: "razorpay", moneyFlow: "hostCollected", providerAccountId: "acc_SampleStory0001", bindingId: connectionId, mode: "test"};
    const program = db.doc(`hostMembershipPrograms/${ORGANIZER}`);
    await t.put(program.path, {...(await program.get()).data(), payment: {...payment, webhookId: "webhookStory00001"}});
    const [plan] = (await db.collection("hostMembershipPlans").where("status", "==", "published").limit(1).get()).docs;
    const prices = Object.fromEntries(Object.entries(plan.data().prices).map(([interval, price]) => [interval, {...price, providerAccountId: payment.providerAccountId}]));
    await t.put(plan.ref.path, {...plan.data(), prices, memberCap: 20});
    // They approve the payments on Razorpay's page, and then leave.
    const {checkoutId} = await step("manageHostMembershipCheckout", "stranger", {action: "prepare", organizerId: ORGANIZER, planId: plan.id, interval: "monthly"});
    razorpay.approve(now.getTime() + 20 * 86400000);
    const {membershipId, membershipStatus} = await step("manageHostMembershipCheckout", "stranger", {action: "refresh", checkoutId});
    t.check(membershipStatus === "active", `they pay for a membership that is ${membershipStatus}`);
    const left = await step("manageMyHostMembership", "stranger", {action: "cancelAtPeriodEnd", membershipId});
    t.check(left.cancelAtPeriodEnd, "they left, and the membership still renews");
  },
  "someone claims the page that lists their group": async (t) => {
    const {step, db} = t;
    await adult(t, "stranger");
    const listing = db.doc(`organizers/${ORGANIZER}`);
    await t.put(listing.path, {...(await listing.get()).data(), ownerUserId: null, hostUserId: null, instagramHandle: "sample.board.games", ownership: {state: "programmatic", ownerUserId: null, primaryHostUserId: null, hostUserIds: [], claimedAt: null, claimedByUid: null}, claim: {state: "unclaimed", claimHref: null, lastClaimRequestId: null}});
    const on = {CATCH_INSTAGRAM_CLAIMS_ENABLED: "true", CATCH_INSTAGRAM_ACCOUNT_ID: "17800000000000001", CATCH_INSTAGRAM_HANDLE: "sample.app"};
    const before = Object.fromEntries(Object.keys(on).map((name) => [name, process.env[name]]));
    Object.assign(process.env, on);
    try {
      await step("startOrganizerClaimVerification", "stranger", {...at, method: "instagramMessage"});
    } finally {
      for (const [name, value] of Object.entries(before)) value === undefined ? delete process.env[name] : process.env[name] = value;
    }
    await step("requestOrganizerClaim", "stranger", {...at, requesterName: "Sample Founder", requesterRole: "founder", message: "I started this group."});
  },
  "a host sends an offer to the guests who asked for it": async (t) => {
    const {step, db, days, PEOPLE} = t;
    await registers(t, 19);
    // The guest list is kept by triggers; here the guest is already on it.
    const [contact] = (await db.collection("organizerContacts").where("linkedUid", "==", PEOPLE.guest).limit(1).get()).docs;
    await t.put(contact.ref.path, {...contact.data(), identityState: "verified", identityConfidence: "verified", ambiguousCandidateContactIds: [], mergedIntoContactId: null});
    const trait = db.doc(`organizerContactTraits/${contact.id}`);
    const {segmentIds: [segmentId]} = (await trait.get()).data();
    const audience = await step("upsertOrganizerSavedAudience", "owner", {...at, requestId: newId("audience"), scope: "organizerCrm", name: "New faces", definition: {join: "all", predicates: [{kind: "computedSegment", segmentId}]}});
    const [template] = (await db.collection("organizerMessageTemplates").where("status", "==", "APPROVED").limit(1).get()).docs;
    const {connectionId, variableNames} = template.data();
    const saved = await step("upsertOrganizerCampaign", "owner", {...at, requestId: newId("campaign"), name: "Winter games", messageClass: "organizerPromotion", savedAudienceId: audience.audienceId ?? audience.audience.audienceId, connectionId, templateId: template.id,
      templateVariables: Object.fromEntries(variableNames.map((name) => [name, "Winter games"])), eventId: null, inviteDestinationKind: null, scheduledAtMillis: Date.parse(days(2))});
    const {campaignId} = saved;
    const seen = await step("previewOrganizerCampaign", "owner", {...at, campaignId, expectedRevision: saved.revision});
    await step("approveOrganizerCampaign", "owner", {...at, campaignId, expectedRevision: seen.revision});
  },
};
