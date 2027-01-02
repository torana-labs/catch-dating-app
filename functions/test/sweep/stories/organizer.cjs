"use strict";

// An organizer's wider work: multi-day programs, contacts, messages,
// connected providers, and guests' cross-paths plans.

const {EVENT, HOUR, ORGANIZER, PLACE, newId, openEvent} = require("./common.cjs");

const at = {organizerId: ORGANIZER};
const {aboutToAnswer} = require("../outsideCalls.cjs");
const longId = (what) => `${newId(what)}-0000000000000000`;

/**
 * Answers for providers while [work] runs, as the stage lets nothing out.
 * [answers] maps an address's path to a reply; secrets are kept in memory.
 */
async function withProviders(host, answers, work) {
  const {SecretManagerServiceClient} = require("@google-cloud/secret-manager");
  const vault = new Map();
  const secrets = {
    createSecret: async () => [{}],
    addSecretVersion: async ({parent, payload}) => {
      const name = `${parent}/versions/${vault.size + 1}`;
      vault.set(name, payload.data);
      return [{name}];
    },
    accessSecretVersion: async ({name}) => [{payload: {data: vault.get(name)}}],
    disableSecretVersion: async () => [{}],
  };
  const kept = {fetch: globalThis.fetch, ...Object.fromEntries(Object.keys(secrets).map((name) => [name, SecretManagerServiceClient.prototype[name]]))};
  globalThis.fetch = async (input, init) => {
    const url = new URL(typeof input === "string" ? input : input.url ?? String(input));
    const reply = url.hostname === host && answers[url.pathname];
    if (reply) aboutToAnswer(host);
    return reply ? new Response(JSON.stringify(reply), {status: 200, headers: {"content-type": "application/json"}}) : await kept.fetch(input, init);
  };
  Object.assign(SecretManagerServiceClient.prototype, secrets);
  try {
    return await work();
  } finally {
    const {fetch, ...originals} = kept;
    globalThis.fetch = fetch;
    Object.assign(SecretManagerServiceClient.prototype, originals);
  }
}

/** A three-day program with a household of two, a hotel, a car and a pickup. */
async function openProgram({step, days, now}) {
  const ms = (count) => Date.parse(days(count));
  const {entityId: programId, revision} = await step("createOrganizerProgram", "owner", {...at, kind: "wedding", title: "Sample weekend", timezone: "Asia/Kolkata",
    startsAtMillis: ms(-1), endsAtMillis: ms(3), rsvpDeadlineAtMillis: ms(1), capabilities: ["arrivalsTransport", "accommodation", "messaging"], requestId: longId("program")});
  const on = {programId};
  await step("updateOrganizerProgram", "owner", {...on, expectedRevision: revision, status: "active"});
  const guest = async (displayName) => (await step("upsertProgramGuest", "owner", {...on, displayName, phoneE164: null, rsvpStatus: "pending"})).entityId;
  const guests = [await guest("Sample Aunt"), await guest("Sample Uncle")];
  const {entityId: householdId} = await step("upsertProgramHousehold", "owner", {...on, label: "The Sample family", primaryContactName: "Sample Aunt", primaryPhoneE164: "+919000000021", memberGuestIds: guests});
  const {entityId: functionId, revision: made} = await step("upsertProgramFunction", "owner", {...on, name: "Welcome dinner", startsAtMillis: ms(1), endsAtMillis: ms(1) + 3 * HOUR, venueName: "Sample Hall"});
  await step("applyProgramFunctionInvitations", "owner", {...on, functionId, invitationMode: "selectedGuests", selectedGuestIds: guests, expectedRevision: made});
  const {entityId: hotelId} = await step("upsertProgramHotel", "owner", {...on, name: "Sample Hotel", address: "1 Sample Road"});
  const {entityId: pickupPointId} = await step("upsertProgramPickupPoint", "owner", {...on, kind: "airport", label: "Arrivals gate", iataCode: "IDR"});
  const {entityId: vendorId} = await step("upsertTransportVendor", "owner", {...at, name: "Sample Cars", programIds: [programId]});
  return {on, programId, guests, householdId, functionId, hotelId, pickupPointId, vendorId, ms, now};
}

module.exports = {
  "an organizer's page moves to their own web address": async ({step, put, db, check}) => {
    const {SecretManagerServiceClient} = require("@google-cloud/secret-manager");
    const dns = require("node:dns/promises");
    const zone = "a".repeat(32);
    // The word "payments" makes the screening hold it for staff.
    const hostname = "www.sunday-payments.test";
    const target = "pages.organizer-sites.test";
    const saved = async () => (await db.doc(`customDomains/${hostname}`).get()).data();
    const live = {id: "b".repeat(32), hostname, status: "active", ssl: {status: "active"}};
    const site = `/client/v4/zones/${zone}/custom_hostnames`;
    const names = ["CUSTOM_DOMAINS_ENABLED", "CUSTOM_DOMAINS_CNAME_TARGET", "CUSTOM_DOMAINS_ZONE_ID", "CUSTOM_DOMAINS_TOKEN_VERSION"];
    const organizer = db.doc(`organizers/${ORGANIZER}`);
    const page = (await organizer.get()).data();
    await put(organizer.path, {...page, ownership: {...page.ownership, state: "userCreated"}});
    // The practice organizer has an address already; this one starts without.
    for (const doc of (await db.collection("customDomains").get()).docs) await doc.ref.delete();
    const before = names.map((name) => [name, process.env[name]]);
    const lookups = {resolveTxt: dns.resolveTxt, resolveCname: dns.resolveCname};
    try {
      await withProviders("api.cloudflare.com", {[site]: {success: true, result: [live]}, [`${site}/${live.id}`]: {success: true, result: live}}, async () => {
        const [{name: token}] = await new SecretManagerServiceClient().addSecretVersion({parent: "projects/sample/secrets/SAMPLE_TOKEN", payload: {data: "sample-token"}});
        Object.assign(process.env, Object.fromEntries(names.map((name, index) => [name, ["true", target, zone, token][index]])));
        const asked = await step("requestOrganizerDomain", "owner", {...at, hostname});
        const on = {hostname, generation: asked.domain.generation};
        await step("adminManageCustomDomains", "staff", {action: "approve", ...on, note: null});
        const {ownershipChallenge} = await saved();
        dns.resolveTxt = async () => [[ownershipChallenge]];
        dns.resolveCname = async () => [target];
        await step("checkOrganizerDomain", "owner", {...at, ...on});
        check((await saved()).status === "active", `the address is ${(await saved()).status} after its records were found`);
        await step("adminManageCustomDomains", "staff", {action: "suspend", ...on, note: "Reported"});
        const paused = await step("getOrganizerDomain", "owner", at);
        check(paused.domain?.problemCode === "suspended", "the owner isn't told the address is paused");
        await step("adminManageCustomDomains", "staff", {action: "unsuspend", ...on, note: "Sorted out"});
        await step("removeOrganizerDomain", "owner", {...at, ...on});
        check((await saved()).status === "removed", "the address still holds after it was removed");
      });
    } finally {
      Object.assign(dns, lookups);
      for (const [name, value] of before) value === undefined ? delete process.env[name] : process.env[name] = value;
    }
  },
  "a household answers, sends its IDs and gets a room": async (t) => {
    const {step, upload, now, check} = t;
    const {on, programId, guests, householdId, functionId, hotelId, ms} = await openProgram(t);
    // Nobody is named for the lunch, so it is open to every guest.
    const {entityId: lunchId} = await step("upsertProgramFunction", "owner", {...on, name: "Farewell lunch", startsAtMillis: ms(2), endsAtMillis: ms(2) + 3 * HOUR, venueName: "Sample Hall"});
    const {token} = await step("issueProgramHouseholdRsvpLink", "owner", {...on, householdId});
    const view = await step("getProgramHouseholdRsvpView", "nobody", {token});
    check(view.members.every(({functions}) => functions.some((entry) => entry.functionId === lunchId)), "a function open to all guests is missing from the family's page");
    if (!view.collectsGuestIds || view.members[0].functions[0].functionId !== functionId) throw new Error(JSON.stringify(view));
    await step("submitProgramHouseholdRsvp", "nobody", {token, messagingConsent: true, responses: guests.map((guestId) => ({guestId, functionId, rsvpStatus: "attending", partySize: 1, responseNote: null})),
      travel: [{guestId: guests[0], kind: "inbound", flightNumber: "XX123", scheduledArrivalAtMillis: now.getTime() + 2 * HOUR, destinationHotelId: hotelId, passengers: 1, luggageUnits: 1}]});
    // One guest sends an ID, and guest relations accept it.
    t.keepFiles(`programs/${programId}`);
    const form = await step("createProgramAssetUpload", "nobody", {token, kind: "guestId", contentType: "image/png", sizeBytes: 100, requestId: newId("idcard")});
    const {programAssetPath} = t.lib("domain/programmes/programAssets.js");
    const {assetId} = form;
    upload(programAssetPath(programId, "guestId", assetId), {bytes: Buffer.from("a small picture"), contentType: "image/png", metadata: {"asset-id": assetId, "program-id": programId, "subject": householdId}});
    const sent = await step("submitProgramGuestId", "nobody", {token, guestId: guests[0], idKind: "passport", numberLast4: "12ab", frontAssetId: assetId, requestId: newId("sendid")});
    const {members} = await step("getProgramGuestIdStatus", "nobody", {token});
    if (members.map(({guestId, status}) => guestId === guests[0] ? status : "").join("") !== "submitted") throw new Error(JSON.stringify(members));
    await step("decideProgramGuestId", "owner", {...on, guestId: guests[0], decision: "accept", expectedRevision: sent.revision, requestId: newId("accept")});
    // Rooms are held, one is given to the guest, and the hotel sees both.
    const {entityId: roomBlockId} = await step("upsertProgramRoomBlock", "owner", {...on, hotelId, label: "Garden rooms", roomType: "Twin", totalRooms: 5, heldForGroupIds: [], startsAtMillis: ms(0), endsAtMillis: ms(3), maxOccupantsPerRoom: 2});
    const {entityId: stayId} = await step("upsertProgramStay", "owner", {...on, guestId: guests[0], hotelId, roomBlockId, roomLabel: "101", status: "confirmed", startsAtMillis: ms(0), endsAtMillis: ms(3)});
    const link = async (kind, subjectId) => (await step("issueProgramWebLink", "owner", {...on, kind, subjectId})).token;
    await step("getProgramHotelHandover", "nobody", {token: await link("hotelHandover", hotelId)});
    const porter = await link("hamperPorter", hotelId);
    await step("getProgramHamperWebView", "nobody", {token: porter});
    await step("upsertProgramHamper", "nobody", {token: porter, stayId, status: "placed", requestId: newId("hamper")});
    await step("getProgramHamperWebView", "nobody", {token: porter});
    await step("getProgramFamilyView", "nobody", {token: await link("family", programId)});
  },
  "a car collects a guest, and a second trip is called off": async (t) => {
    const {step, now} = t;
    const {on, guests, hotelId, pickupPointId, vendorId, ms} = await openProgram(t);
    // A team member gets an invite to their own number and takes the desk.
    const {entityId: inviteId} = await step("inviteProgramStaff", "owner", {...on, phoneNumber: "+919800000004", displayName: "Sample Dispatcher", duties: [{duty: "transportDispatcher", pickupPointIds: [], hotelIds: []}], expiresAtMillis: ms(2)});
    await step("claimProgramStaffInvite", "stranger", {inviteId});
    const ready = async (guestId) => {
      const {entityId: legId, revision} = await step("upsertProgramTravelLeg", "owner", {...on, guestId, kind: "inbound", flightNumber: "XX123", scheduledArrivalAtMillis: now.getTime() - HOUR, pickupPointId, destinationHotelId: hotelId, passengers: 1, luggageUnits: 1, requiredCapabilities: [], dedicatedVehicle: false});
      const done = await step("setProgramTravelReadiness", "stranger", {...on, legId, action: "markReady", expectedRevision: revision, clientOperationId: newId("ready"), observedAtMillis: now.getTime()});
      return {legId, revision: done.revision};
    };
    // Two guests who ride together, until one of them doesn't.
    const legFor = async (guestId) => (await step("upsertProgramTravelLeg", "owner", {...on, guestId, kind: "outbound", flightNumber: "XX321", scheduledArrivalAtMillis: ms(3), pickupPointId, destinationHotelId: hotelId, passengers: 1, luggageUnits: 1, requiredCapabilities: [], dedicatedVehicle: false})).entityId;
    const together = {...on, label: "The cousins", dedicatedVehicle: false};
    const riders = [await legFor(guests[0]), await legFor(guests[1])];
    const {entityId: partyId, revision: partyRevision} = await step("upsertProgramTravelParty", "owner", {...together, legIds: riders});
    await step("upsertProgramTravelParty", "owner", {...together, partyId, expectedRevision: partyRevision, legIds: riders.slice(0, 1)});
    const send = async (leg, plateDisplay) => await step("dispatchProgramTrip", "stranger", {...on, pickupPointId, destinationHotelId: hotelId, vehicleClassId: "sedan", plateDisplay, vendorId, legIds: [leg.legId], expectedLegRevisions: [leg], clientOperationId: newId("dispatch")});
    const first = await send(await ready(guests[0]), "MP09 AB 1234");
    const second = await send(await ready(guests[1]), "MP09 AB 5678");
    const link = async (kind, subjectId) => (await step("issueProgramWebLink", "owner", {...on, kind, subjectId})).token;
    const trip = await step("getProgramDriverTrip", "nobody", {token: await link("driverTrip", first.tripId)});
    if (trip.passengers.length !== 1) throw new Error(JSON.stringify(trip));
    await step("markProgramTripArrived", "stranger", {...on, tripId: first.tripId, expectedRevision: first.revision, clientOperationId: newId("arrived")});
    await step("voidProgramTrip", "stranger", {...on, tripId: second.tripId, expectedRevision: second.revision, reason: "The guest took a taxi", clientOperationId: newId("void")});
    const sheet = await step("getProgramVendorRunSheet", "nobody", {token: await link("vendorRunSheet", vendorId)});
    if (sheet.trips.length !== 1) throw new Error(JSON.stringify(sheet));
  },
  "a guest list comes in from a file, twice over": async (t) => {
    const {step} = t;
    const eventId = await openEvent(t);
    await step("importEventAttendees", "owner", {eventId, importKey: longId("import"), fileName: "guests.csv", format: "csv", rows: [{rowId: "row-1", displayName: "Sample Friend", phone: "+919000000031", status: "registered"}]});
    const file = {fileName: "more-guests.csv", contentBase64: Buffer.from("Name,Phone\nSample Friend,+919000000031\nSample Cousin,+919000000032\n").toString("base64")};
    const ask = {idempotencyKey: longId("list"), surface: "website", input: {eventId, file}};
    const {previewHash} = await step("importGuestList", "owner", {...ask, mode: "preview"});
    await step("importGuestList", "owner", {...ask, mode: "apply", confirm: {commandId: "guests.import-list", previewHash}});
    const {docs} = await t.db.collection("eventAttendees").where("eventId", "==", eventId).get();
    if (docs.length !== 2) throw new Error(`${docs.length} guests on the list`);
  },
  "a host sets up a nudge, pauses it and brings it back": async (t) => {
    const {step} = t;
    const eventId = await openEvent(t);
    const scope = {kind: "event", eventId};
    const {moment: {momentId}} = await step("upsertOrganizerMoment", "owner", {scope, name: "Say hello", initiation: {kind: "manual"}, sense: "audience", audience: {kind: "eventParticipants", statuses: ["signedUp"]},
      action: {kind: "push", notificationType: "eventReminder", preferenceKey: "eventReminders"}});
    const states = [];
    for (const name of ["armOrganizerMoment", "pauseOrganizerMoment", "resumeOrganizerMoment"]) states.push((await step(name, "owner", {scope, momentId})).moment.status);
    if (states.join() !== "armed,paused,armed") throw new Error(states.join());
  },
  "two records of one person are told apart, joined and split again": async (t) => {
    const {step, db, lib} = t;
    const add = async (displayName) => (await step("createOrganizerContact", "owner", {...at, displayName, phoneE164: "+919000000041"})).contactId;
    const ids = [await add("Sample Friend"), await add("S. Friend")];
    const candidateId = lib("domain/audience/organizerContactMergeReview.js").organizerContactMergeCandidateId(ORGANIZER, [...ids].sort());
    const review = {...at, candidateId, contactIds: ids};
    const {revision: decided} = await step("reviewOrganizerContactMergeCandidate", "owner", {...review, decision: "differentPeople", expectedRevision: null});
    await step("reviewOrganizerContactMergeCandidate", "owner", {...review, decision: "reopen", expectedRevision: decided});
    const revisions = await Promise.all(ids.map(async (id) => (await db.doc(`organizerContacts/${id}`).get()).data().revision));
    const {receiptId: mergeReceiptId} = await step("mergeOrganizerContacts", "owner", {...at, survivorContactId: ids[0], sourceContactId: ids[1], survivorRevision: revisions[0], sourceRevision: revisions[1], confirmConflicts: true, idempotencyKey: longId("merge")});
    await step("unmergeOrganizerContacts", "owner", {...at, mergeReceiptId, idempotencyKey: longId("unmerge")});
    // The host writes to one of them from their own phone.
    const task = await step("prepareOrganizerManualSendTask", "owner", {...at, contactId: ids[0], requestId: newId("send"), intent: "individualConversation", prefillText: "See you on Friday!"});
    const on = {...at, taskId: task.taskId, expectedRevision: task.revision};
    await step("validateOrganizerManualSendTaskLaunch", "owner", on);
    await step("openOrganizerManualSendTask", "owner", on);
  },
  "a guest and the hosts write to each other": async (t) => {
    const {step, db, put, PEOPLE} = t;
    await step("startOrganizerConversation", "guest", {...at, hostUid: PEOPLE.owner});
    const [contact] = (await db.collection("organizerContacts").get()).docs;
    // The guest's own record at this organizer, matched to their account.
    await put(contact.ref.path, {...contact.data(), linkedUid: PEOPLE.stranger, identityState: "verified", identityConfidence: "verified", ambiguousCandidateContactIds: [], mergedIntoContactId: null});
    await step("startOrganizerContactConversation", "owner", {...at, contactId: contact.id});
  },
  "a warned guest appeals": async (t) => {
    const {step, db, PEOPLE} = t;
    await step("adminTakeAccountSafetyAction", "staff", {uid: PEOPLE.stranger, kind: "warn", durationDays: null, reasonCode: "rude_messages", messageToUser: "Please keep messages kind.", caseTargetPath: null, notifyReporter: false, appealable: true, note: "Two complaints"});
    const {docs: [action]} = await db.collection("accountSafetyActions").where("uid", "==", PEOPLE.stranger).get();
    await step("submitSafetyAppeal", "stranger", {actionId: action.id, text: "I think there was a mix-up."});
  },
  "the team's links and notes reach the public page": async (t) => {
    const {step, db, check, lib} = t;
    const {organizerContribution} = lib("surfaces/website/publicPages/sourceProjections.js");
    const {liveMarkets, rebuildOrganizerScope} = lib("surfaces/website/publicPages/rebuild.js");
    const organizer = async () => (await db.doc(`organizers/${ORGANIZER}`).get()).data();
    const seen = async () => (await db.doc(`organizerPublicPage/${ORGANIZER}`).get()).data();
    const contribution = async () => organizerContribution(ORGANIZER, await organizer(), liveMarkets);
    /** Saves, and expects the page to be rebuilt for it, as the trigger decides. */
    const save = async (what, payload, person = "owner") => {
      const before = await contribution();
      const answer = await step("manageOrganizerOwnerPage", person, {...at, requestId: newId("page"), ...payload});
      check(before && before !== await contribution(), `${what} never reached the public page`);
      await rebuildOrganizerScope(db, ORGANIZER, {fanOut: false});
      return answer;
    };
    await save("a link", {action: "setLinks", links: [{id: "shop", label: "Tote bags", url: "https://example.com/shop", icon: "shop", pinned: false, subtitle: null, showUntil: null}]});
    check((await seen()).links.some((link) => link.id === "shop"), "a saved link is not on the page");
    // The sample organizer comes with notes of its own.
    for (const note of (await organizer()).publicNotes ?? []) await save("a removed note", {action: "removeNote", noteId: note.id});
    const {notes: [first]} = await save("a note", {action: "addNote", text: "We meet at the north gate.", pinned: true});
    const {notes: both} = await save("a second note", {action: "addNote", text: "Bring a light."});
    check(both.length === 2 && both[0].id === first.id, `the pinned note does not lead: ${JSON.stringify(both)}`);
    check((await seen()).notes.map((note) => note.text).join("|") === "We meet at the north gate.|Bring a light.", "guests see other notes than the team wrote");
    await save("an unpinned note", {action: "pinNote", noteId: first.id, pinned: false});
    await save("a removed note", {action: "removeNote", noteId: first.id});
    check((await seen()).notes.length === 1, "a removed note is still on the page");
  },
  "a visitor reviews an unclaimed organizer once an event is over": async (t) => {
    const {step, db, days, check} = t;
    const listing = (await db.doc(`organizers/${ORGANIZER}`).get()).data();
    await t.put(`organizers/${ORGANIZER}`, {...listing, ownerUserId: null, hostUserId: null, publicPage: {...listing.publicPage, indexStatus: "indexReady"},
      ownership: {state: "programmatic", ownerUserId: null, primaryHostUserId: null, hostUserIds: [], claimedAt: null, claimedByUid: null}, claim: {state: "unclaimed", claimHref: null, lastClaimRequestId: null}});
    const page = (await db.doc(`organizerPublicPage/${ORGANIZER}`).get()).data();
    await t.put(`organizerPublicPage/${ORGANIZER}`, {...page, pastMoments: [{event: {startTime: days(-1.1), endTime: days(-1)}}]});
    const {review} = await step("createPublicOrganizerReview", "stranger", {...at, rating: 4, reviewerName: "Sample Visitor", isAnonymous: false, comment: "A friendly evening.", submittedFromPath: listing.publicPage.canonicalPath});
    check(review.verificationStatus === "unverified", "an open review counts as one from a guest");
  },
  "an event sold on another site keeps its guest list in step": async (t) => {
    const {step, db, days} = t;
    const eventId = await openEvent(t, {externalOrigin: {provider: "luma"}, eventSuccessDefaults: {enabled: true, selectedModuleIds: [], moduleSelectionConfigured: true}});
    const event = {id: "evt-sample0001", name: "Open evening", platform: "luma", access: "manage", start_at: days(5)};
    const answers = {
      "/v1/calendars/get": {id: "cal-sample0001", name: "Sample calendar"},
      "/v1/events/get": {event},
      "/v1/calendars/events/list": {entries: [event], has_more: false},
      "/v1/events/guests/list": {entries: [{id: "gst-sample0001", user_name: "Sample Friend", phone_number: "+919000000051", user_email: "friend@example.com", approval_status: "approved", registered_at: days(-1), event_tickets: []}], has_more: false},
    };
    await withProviders("public-api.luma.com", answers, async () => {
      const on = {...at, eventId}, apiKey = "sample-key-0000000001";
      const {events: [{externalEventId}]} = await step("listOrganizerLumaEvents", "owner", {...on, apiKey});
      await step("connectOrganizerLumaProvider", "owner", {...on, externalEventId, apiKey});
      const {createdCount} = await step("syncOrganizerProviderEvent", "owner", {...on, clientOperationId: longId("sync")});
      if (createdCount !== 1) throw new Error(`${createdCount} guests came in`);
    });
    const {docs} = await db.collection("eventAttendees").where("eventId", "==", eventId).get();
    if (docs.length !== 1) throw new Error(`${docs.length} guests on the list`);
  },
  "an organizer sends from its own WhatsApp number": async (t) => {
    const {step} = t;
    const waba = "100000000000001", phone = "100000000000002", business = "100000000000003";
    const kept = {...process.env};
    // The runner's settings leave these two out.
    Object.assign(process.env, {META_WHATSAPP_APP_ID: "sample", META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID: "sample", META_WHATSAPP_GRAPH_VERSION: "v23.0"});
    const answers = Object.fromEntries(Object.entries({
      "oauth/access_token": {access_token: "sample-access-token"},
      [waba]: {id: waba, owner_business_info: {id: business}},
      [`${waba}/phone_numbers`]: {data: [{id: phone}]},
      [`${waba}/subscribed_apps`]: {success: true},
      [`${phone}/register`]: {success: true},
      [phone]: {id: phone, display_phone_number: "+91 90000 00061", verified_name: "Sample Club", quality_rating: "GREEN", messaging_limit_tier: "TIER_250"},
      [`${waba}/message_templates`]: {data: [{id: "200000000000001", name: "event_reminder", language: "en", status: "APPROVED", category: "UTILITY", parameter_format: "POSITIONAL", components: [{type: "BODY", text: "Hi {{1}}, see you soon.", example: {body_text: [["Asha"]]}}]}]},
      [`${phone}/messages`]: {messages: [{id: "wamid.sample0001"}]},
    }).map(([name, reply]) => [`/v23.0/${name}`, reply]));
    try {
      await withProviders("graph.facebook.com", answers, async () => {
        const {connection: {connectionId}} = await step("completeOrganizerWhatsappConnection", "owner", {...at, authorizationCode: "sample-code-00000000000001", wabaId: waba, phoneNumberId: phone, businessId: business});
        const {templates: [template]} = await step("syncOrganizerWhatsappTemplates", "owner", {...at, connectionId});
        await step("sendOrganizerWhatsappTest", "owner", {...at, connectionId, templateId: template.templateId, toE164: "+919000000062", templateVariables: Object.fromEntries(template.variableNames.map((name) => [name, "Sample Friend"]))});
        await step("disconnectOrganizerWhatsappConnection", "owner", {...at, connectionId});
        t.check((await t.db.doc(`organizerSenderConnections/${connectionId}`).get()).data().status === "disconnected", "the number is still connected after leaving");
      });
    } finally {
      for (const name of ["META_WHATSAPP_APP_ID", "META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID", "META_WHATSAPP_GRAPH_VERSION"]) {
        if (kept[name] === undefined) delete process.env[name];
        else process.env[name] = kept[name];
      }
    }
  },
  "an organizer sets up payouts with Razorpay after a slip in the bank details": async (t) => {
    const {step, refuses, check, swap, without, db, lostOne} = t;
    await without("organizerPaymentConnections");
    const asked = [];
    let bankRefuses = true;
    // Razorpay's own client, one step before the network.
    const API = require("razorpay/dist/api.js");
    let account = null;
    const answer = (method) => async ({url, data}) => {
      asked.push(`${method} ${url}`);
      const exists = account;
      if (method === "post" && url === "/accounts") account ??= {id: "acc_SampleStory001", status: "created", notes: data.notes};
      aboutToAnswer("api.razorpay.com");
      if (method === "post" && url === "/accounts") {
        if (exists) throw {statusCode: 400, error: {description: "Merchant email already exists for account - SampleStory001."}};
        return account;
      }
      if (url.endsWith("/stakeholders")) return method === "get" ? {items: asked.filter((entry) => entry === `post ${url}`).map(() => ({id: "sth_Sample0001"}))} : {id: "sth_Sample0001"};
      if (method === "post" && url.endsWith("/products")) return {id: "acc_prd_Sample0001", activation_status: "requested", requirements: []};
      if (method === "patch" && bankRefuses) throw {statusCode: 400, error: {description: "The IFSC code is wrong."}};
      if (url.includes("/products/")) return {id: "acc_prd_Sample0001", activation_status: "activated", requirements: []};
      return {...account, status: "activated"};
    };
    for (const method of ["get", "post", "patch"]) swap(API.prototype, method, answer(method));
    const details = {...at, legalBusinessName: "Sample Evenings", businessType: "proprietorship", contactName: "Sample Owner", email: "owner@example.com", phone: "+919000000071", businessModel: "Weekly socials", businessPan: "AAAAA0000A",
      bankAccountNumber: "000000000000", ifscCode: "SAMP0000001", beneficiaryName: "Sample Owner", stakeholderName: "Sample Owner", stakeholderEmail: "owner@example.com", stakeholderPhone: "+919000000071", stakeholderPan: "AAAAA0000A",
      stakeholderOwnershipPercent: 100, stakeholderIsDirector: false, stakeholderIsExecutive: true, termsAccepted: true};
    await refuses("createRazorpayHostPaymentAccount", "owner", details, "The IFSC code is wrong.");
    bankRefuses = false;
    const made = await step("createRazorpayHostPaymentAccount", "owner", details);
    check(made.onboardingStatus === "complete", `the account is ${made.onboardingStatus}`);
    // Asked again for the same account or the same product, Razorpay has only the one.
    for (const once of ["post /accounts/acc_SampleStory001/stakeholders", ...(lostOne() ? [] : ["post /accounts", "post /accounts/acc_SampleStory001/products"])]) {
      check(asked.filter((entry) => entry === once).length === 1, `trying again did "${once}" ${asked.filter((entry) => entry === once).length} times: ${asked.join(", ")}`);
    }
    const {connection} = await step("refreshRazorpayHostPaymentAccount", "owner", at);
    check(connection.accountId === made.accountId, "a refresh lost the account");
    const {docs} = await db.collection("organizerPaymentConnections").get();
    check(docs.length === 1, `${docs.length} connections for one account`);
  },
  "an organizer sets up payouts with Stripe and comes back to finish": async (t) => {
    const {step, check, providers, without, db} = t;
    await without("organizerPaymentConnections");
    const stripe = providers.openStripe();
    for (let visit = 0; visit < 2; visit += 1) {
      const {onboardingUrl} = await step("createStripeHostOnboardingLink", "owner", {...at, country: "us", defaultCurrency: "usd"});
      check(onboardingUrl === "https://connect.stripe.com/setup/sample", "there is no page to finish on");
    }
    check(stripe.accounts() === 1, `one organizer has ${stripe.accounts()} accounts`);
    await step("refreshStripeHostPaymentAccount", "owner", at);
    const {docs} = await db.collection("organizerPaymentConnections").get();
    check(docs.length === 1, `${docs.length} connections for one account`);
  },
  "a host shares a photo from the night and takes it back": async (t) => {
    const {step, check, put, db, upload, keepFiles, swap, stamp, now, PEOPLE} = t;
    const sharp = require("sharp");
    const {File} = require("@google-cloud/storage");
    await t.without("eventHostPhotos");
    const removed = new Set();
    swap(File.prototype, "delete", async function gone() {
      aboutToAnswer("storage.googleapis.com");
      removed.add(this.name);
      return [{}];
    });
    const event = db.doc(`events/${EVENT}`), photoId = "storyPhoto0000000001";
    await put(event.path, {...(await event.get()).data(), startTime: stamp(new Date(now.getTime() - HOUR)), endTime: stamp(new Date(now.getTime() + HOUR))});
    const original = `events/${EVENT}/hostPhotoUploads/${photoId}/original.jpg`, folder = `events/${EVENT}/hostPhotos/${photoId}`;
    const saved = keepFiles(folder);
    upload(original, {bytes: await sharp({create: {width: 60, height: 40, channels: 3, background: "#3366cc"}}).jpeg().toBuffer(), contentType: "image/jpeg", metadata: {uploaderUid: PEOPLE.owner}});
    const on = {eventId: EVENT, photoId};
    const {photo} = await step("addEventHostPhoto", "owner", on);
    check(photo.width === 60 && photo.height === 40 && saved().length === 2, `the photo was kept as ${saved().length} files, ${photo.width} by ${photo.height}`);
    check(removed.has(original), "the original, with where it was taken, is still there");
    const {photos} = await step("listEventHostPhotos", "owner", {eventId: EVENT});
    check(photos.some((entry) => entry.photoId === photoId), "the photo isn't on the event");
    await step("deleteEventHostPhoto", "owner", on);
    check((await db.collection("eventHostPhotos").get()).empty, "the photo is still on the event");
    check([...removed].filter((name) => name.startsWith(folder)).length === 2, `taking it back left files behind: ${[...removed].join(", ")}`);
  },
  "a guest who came adds a photo, and the host lets the others see it": async (t) => {
    const {step, check, put, db, upload, keepFiles, swap, stamp, now, PEOPLE} = t;
    const sharp = require("sharp");
    const {File} = require("@google-cloud/storage");
    await t.without("eventHostPhotos");
    swap(File.prototype, "delete", async () => {
      aboutToAnswer("storage.googleapis.com");
      return [{}];
    });
    const event = db.doc(`events/${EVENT}`), booking = db.doc(`eventBookings/${EVENT}_${PEOPLE.guest}`), plan = db.doc(`eventSuccessPlans/${EVENT}`);
    const photoId = "storyPhoto0000000002", on = {eventId: EVENT, photoId};
    await put(event.path, {...(await event.get()).data(), startTime: stamp(new Date(now.getTime() - HOUR)), endTime: stamp(new Date(now.getTime() + HOUR))});
    await put(booking.path, {...(await booking.get()).data(), eventId: EVENT, uid: PEOPLE.guest, status: "attended"});
    await put(plan.path, {...(await plan.get()).data(), guestPhotos: true});
    keepFiles(`events/${EVENT}/hostPhotos/${photoId}`);
    upload(`events/${EVENT}/guestPhotoUploads/${PEOPLE.guest}/${photoId}/original.jpg`, {bytes: await sharp({create: {width: 60, height: 40, channels: 3, background: "#cc6633"}}).jpeg().toBuffer(), contentType: "image/jpeg", metadata: {uploaderUid: PEOPLE.guest}});
    // The automatic check doesn't answer here, so the photo waits for the host.
    const {photo} = await step("addEventHostPhoto", "guest", on);
    check(photo.status === "held" && photo.mine, `the photo is ${photo.status}`);
    await step("showEventHostPhoto", "owner", on);
    const {photos} = await step("listEventHostPhotos", "guest", {eventId: EVENT});
    check(photos.some((entry) => entry.photoId === photoId && entry.status === "shown"), "the photo still waits for the host");
    await step("deleteEventHostPhoto", "guest", on);
    check((await db.collection("eventHostPhotos").get()).empty, "the photo is still on the event");
  },
  "two guests plan to go to an event together, and one calls it off": async (t) => {
    const {step, backstage, db, put, lib, stamp, days, PEOPLE} = t;
    // Neither has been reported.
    for (const collection of ["reports", "moderationFlags"]) await t.without(collection);
    // The pilot runs in one city only, so the organizer and the venue are there.
    const organizer = db.doc(`organizers/${ORGANIZER}`);
    await put(organizer.path, {...(await organizer.get()).data(), location: "in-mh-mumbai", locationMarketId: "in-mh-mumbai"});
    const venue = {...PLACE, latitude: 19.07, longitude: 72.87};
    const eventId = await openEvent(t, {meetingLocation: venue, startingPointLat: venue.latitude, startingPointLng: venue.longitude});
    await step("adminUpdateEventDetails", "staff", {eventId, reviewNote: "Pilot event", fields: {crossPathsDiscoveryEnabled: true}});
    // Two people whose full profiles match, saved by the app itself.
    const {crossPathsProfileFingerprint} = lib("domain/connections/crossPaths/showcaseEligibility.js");
    for (const [person, gender, interest] of [["guest", "man", "woman"], ["stranger", "woman", "man"]]) {
      const uid = PEOPLE[person], ref = db.doc(`users/${uid}`), data = (await ref.get()).data();
      const of = (list) => [0, 1, 2].map((index) => ({...list[0], position: index}));
      await put(ref.path, {...data, gender, interestedInGenders: [interest], dateOfBirth: stamp(new Date(days(-30 * 365))), minAgePreference: 20, maxAgePreference: 45, relationshipGoal: "relationship", prefsHideRelationshipGoal: false,
        prefsShowInCrossPaths: true, profileComplete: true, deleted: false, synthetic: false, profilePhotos: of(data.profilePhotos).map((photo) => ({...photo, id: `photo-${photo.position}`})),
        profilePrompts: of(data.profilePrompts).map(({position, ...prompt}) => ({...prompt, promptId: `prompt-${position}`}))});
      await backstage(() => lib("domain/profiles/syncPublicProfile.js").syncUserProfileProjectionsHandler(uid));
      // Nothing in the product writes this approval since its Admin screen went.
      const then = stamp(t.now);
      await put(`crossPathsShowcaseEligibility/${uid}`, {status: "eligible", reasonCodes: [], ruleVersion: 1, reviewVersion: 1, profileFingerprint: crossPathsProfileFingerprint((await db.doc(`publicProfiles/${uid}`).get()).data()),
        reviewChecklist: {primaryPortraitClear: true, profileRepresentsCurrentMember: true, showcasePolicyReviewed: true}, reviewNote: "Looks right", reviewedByUid: PEOPLE.staff, reviewedAt: then, updatedAt: then});
      await step("signUpForFreeEvent", person, {eventId});
      await step("setCrossPathsEventConsent", person, {eventId, enabled: true, termsVersion: 1, source: "event_detail"});
    }
    const {suggestions: [suggestion]} = await step("getCrossPathsSuggestions", "guest", {eventIds: [eventId], sessionId: longId("session")});
    const {invitationId} = await step("sendCrossPathsInvitation", "guest", {eventId, recipientUid: PEOPLE.stranger, suggestionToken: suggestion.suggestionToken});
    await step("respondCrossPathsInvitation", "stranger", {invitationId, decision: "accept"});
    await step("cancelCrossPathsInvitationOrPlan", "guest", {invitationId});
  },
};
