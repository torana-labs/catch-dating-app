"use strict";

// The practice world for screens: the sweep's one record of every kind, plus
// one more for every value a status can have, so no list opens empty and every
// badge, tab and filter has something to show.

module.exports = {records, get PAYMENT_ID() {
  return PAYMENT_ID;
}, get CONNECTION_ID() {
  return CONNECTION_ID;
}};

const {createHash} = require("node:crypto");
const {build, failures} = require("../sweep/contractValues.cjs");
const world = require("../sweep/world.cjs");

const STATUSES = ["status", "state", "decision", "stage", "kind", "type", "reviewState", "publicationState", "lifecycle",
  "sourceKind", "category"];
/** Every other record belongs to one of these, or they exist once: one of each. */
const SHARED = /^(?:users|organizers|events|config|publicProfiles|salesIntelligencePolicies|salesDemoCapabilities)$/u;
/** Records kept under their organizer's or person's own id, who must exist. */
const BELONGS = /\/\{(?:organizerId|uid)\}$/u;

/** A guest checkout's id is made of the event, the guest and their request. */
const PAYMENT_ID = "pp_" + createHash("sha256").update(JSON.stringify([world.idFor("eventId"), world.PEOPLE.guest,
  world.idFor("requestId")])).digest("hex").slice(0, 32);

/** Records whose id is made of their own fields, as the backend makes it. */
const NAMED = {
  // Every guest checkout shares one ledger; this kind has ids of its own.
  PublicEventPaymentDocument: () => PAYMENT_ID,
  programResourceViews: ({programId, kind, resourceId}) => `${programId}__${kind}__${resourceId}`,
  programHotelRoomViews: ({programId, hotelId}) => `${programId}__${hotelId}`,
  programGuestDirectoryViews: ({kind, sourceId}) => `${kind}__${sourceId}`,
  // An imported event never shares an id with one of ours.
  externalEvents: (plain, id) => id.replace(/^event/u, "outer"),
  hostEventMembershipViews: ({eventId, organizerId, attendeeId}) => {
    const {membershipIdentity} = require("../../lib/domain/live/eventSuccess/operations/membershipReader.js");
    return membershipIdentity({context: {mode: "live", eventId, organizerId}, attendeeId});
  },
  // Someone has one grant for an event; the others belong to other people.
  eventStaffGrants: ({eventId, uid}) => `${eventId}__${uid}`,
  // So has someone who works a program; a grant taken back is an older one.
  programStaffGrants: ({programId, uid, status}) => status === "active" && `${programId}__${uid}`,
  hostEventAssistanceSettingViews: ({eventId, organizerId}) => LIVE.setting(eventId, organizerId),
  hostEventRuntimeViews: ({eventId, organizerId}) => LIVE.runtime(eventId, organizerId),
  hostEventGroupProgressViews: ({eventId, organizerId}) => LIVE.progress(eventId, organizerId),
  hostEventAccountabilityViews: ({eventId, attendeeId}) => `${eventId}_${attendeeId}`,
  salesContactRelationships: ({relationshipId}) => relationshipId,
  testRecords: ({recordId}) => recordId,
  // Everyone else's place in the chat is their own; the guest has joined.
  hostMemberships: (plain, id) => `hm_${createHash("sha256").update(id).digest("hex")}`,
  eventChatMemberships: ({eventId, uid, status}) => status === "joined" &&
    createHash("sha256").update(JSON.stringify([eventId, uid])).digest("hex"),
};

/** Records that others mention under more than one name: the form's published version and response, a room block, a guest. */
const SAME = {versionId: ["activeVersionId", "formVersionId", "latestVersionId", "publishedVersionId"],
  responseId: ["latestResponseId", "sourceResponseId", "submittedResponseId"], roomBlockId: ["suggestedRoomBlockId"],
  // A household's members, and who gets its link, are guests on the list.
  guestId: ["memberGuestId", "contactGuestId", "primaryContactGuestId"]};
const RENAMED = new Map(Object.entries(SAME).flatMap(([name, others]) => others.map((other) => [world.idFor(other), world.idFor(name)])));
const oneName = (value) => Array.isArray(value) ? value.map(oneName) : value && typeof value === "object" ?
  Object.fromEntries(Object.entries(value).map(([key, entry]) => [key, oneName(entry)])) : RENAMED.get(value) ?? value;

/** Fields a contract can't describe fully, but a screen or Function relies on. */
const ROOMLESS = "guest000000000000002";
const FILTERED = {questionId: "question000000000002", label: "Sample choice", options: [{value: "level1", label: "First level"},
  {value: "level2", label: "Second level"}]};
const SECOND_CONTACT = "contact0000000000002";
/** The ids the live console looks its settings up by. */
const LIVE = {
  setting: (eventId, organizerId) => require("../../lib/domain/live/eventSuccess/operations/policySettings.js")
    .settingId({context: {mode: "live", eventId, organizerId}, groupId: "event:whole", workflowKind: "lateJoin"}),
  progress: (eventId, organizerId) => require("../../lib/domain/live/eventSuccess/operations/groupProgressSource.js")
    .progressIdentity({mode: "live", eventId, organizerId}, "event:whole"),
  runtime: (eventId, organizerId) => require("../../lib/domain/live/eventSuccess/operations/runtimeConfigRecords.js")
    .runtimeConfigId({mode: "live", eventId, organizerId}),
};
const cover = ({branding}, id) => branding && {branding: {...branding, coverImagePath: `programs/${id}/branding/cover.jpg`}};
/** How a connected agent is named: longer than a record's id. */
const CONNECTION_ID = "connection000000000000001";
/** The page the practice organizer's own contract sample gives it. */
const PAGE_PATH = "/organizers/indore/sample-organizer/";
const nights = (startsAt) => ({...startsAt, _seconds: startsAt._seconds + 3 * 86400});
/** Marks of made-up data keep a record off the public site, where these belong. */
const REAL = {seedPrefix: undefined, scenario: undefined, demoOps: undefined, demoOpsId: undefined, demoOpsCommand: undefined};
/** Counts that change by one as records come and go: high enough never to run out. */
const plenty = (counts) => Object.fromEntries(Object.entries(counts).map(([key, value]) => [key, typeof value === "number" ? 50 : value]));
/** A message sent by hand goes to a group, never to one person. */
const eventMoment = ({action, scopeKind}) => scopeKind === "program" ? {} : ({action: {...action, kind: "push"},
  sense: "audience", initiation: {kind: "manual"}, audience: {kind: "eventParticipants", statuses: ["signedUp"]}});
/** A route with a drawn path is the second version of a route. */
const drawn = (format) => format?.activityDetails?.routePlan?.path ? {eventFormat: {...format, activityDetails: {...format.activityDetails,
  routePlan: {...format.activityDetails.routePlan, version: 2}}}} : {};
const FACTS = {
  events: (now, {eventFormat}) => ({...REAL, ...drawn(eventFormat)}),
  hostDirectorySummaries: (now, {summary, segmentCounts}) => ({summary: plenty(summary), segmentCounts: {...plenty(segmentCounts),
    new_to_organizer: 50}}),
  organizerProgramViews: (now, plain, id) => ({...plenty({guestCount: 0, repliedGuestCount: 0, flyingInCount: 0}), ...cover(plain, id)}),
  // The settings a guest pays by are the ones the host chose.
  eventSetupPreferences: (now, {preferences, revision}) => ({paymentTerms:
    require("../../lib/domain/formats/eventSetupPreferences/resolve.js").eventPaymentTermsFromPreferences(preferences, revision)}),
  publicOrganizers: () => ({publicPagePath: PAGE_PATH}),
  hostEventAssistanceSettingViews: (now, {eventId, organizerId, view}) => ({settingId: LIVE.setting(eventId, organizerId),
    groupId: "event:whole", workflowKind: "lateJoin", sourceCoverage: "complete", incompleteSource: null,
    ...(view && {view: {...view, groupId: "event:whole", workflowKind: "lateJoin",
      ownRevision: 0, own: null, status: "unconfigured", origin: "none", effective: null, suggested: null}})}),
  hostEventRuntimeViews: (now, {eventId, organizerId, view}) => ({runtimeId: LIVE.runtime(eventId, organizerId),
    sourceCoverage: "complete", incompleteSource: null, ...(view && {view: {...view, status: "unconfigured", runtime: null, revision: 0,
      eventEnd: now.getTime() + 5.125 * 86400000}})}),
  // The whole event is one group, and it has not set off yet.
  hostEventGroupProgressViews: (now, {eventId, organizerId, view}) => ({progressId: LIVE.progress(eventId, organizerId),
    groupId: "event:whole", sourceCoverage: "complete", incompleteSource: null, ...(view && {view: {...view, groupId: "event:whole",
      revision: 0, freshness: "unconfirmed", progress: null, guidance: null, destinations: []}})}),
  // Photos are kept under their owner's name.
  users: (now, {profilePhotos}, uid) => ({profilePhotos: profilePhotos?.map((photo) => ({...photo,
    storagePath: `users/${uid}/photo.jpg`, thumbnailStoragePath: `users/${uid}/photo-small.jpg`}))}),
  accessApplications: () => ({city: "in-mp-indore", inviteCode: "SAMPLE2026", instagramHandle: "sample.person"}),
  // A rule for every answer: only one that waits for an answer has a condition.
  hostFormAutomationRuleViews: (now, {row}) => ({row: {...row, trigger: "responseSubmitted", condition: null, triggerEventId: null}}),
  // A published form also asks something its answers can be filtered by.
  organizerFormVersions: (now, {definition}) => ({definition: {...definition, sections: definition.sections.map((section, at) =>
    (at || !section.questions.length ? section : {...section, questions: [...section.questions, {...section.questions[0], ...FILTERED,
      key: "level", kind: "singleChoice", canonicalFieldId: null, privacyClass: "organizerCustom", hostPresentation: "filterable",
      options: FILTERED.options.map((option, place) => ({optionId: `option00000000000000${place + 1}`, ...option}))}]}))}}),
  hostFormVersionFilters: (now, {answerFilterOptions}) => ({answerFilterOptions: answerFilterOptions.length ? [FILTERED] : []}),
  // A rule someone may switch on.
  organizerMoments: (now, moment) => eventMoment(moment),
  organizerMomentViews: (now, {scopeKind, moment}) => ({moment: {...moment, ...eventMoment({...moment, scopeKind})}}),
  adminInboxItems: (now) => {
    const at = now.toISOString();
    return {waitingSince: at, updatedAt: at, doneAt: null, snoozedUntil: null, nominatorUid: world.PEOPLE.staff,
      recommendation: null, dismissal: null, listingEvent: null};
  },
  externalEvents: () => ({canonicalHostId: world.idFor("organizerId")}),
  // A marked number is a whole one, here nobody's, and each mark's id is made of what it marks.
  testRecords: (now, {kind, value}) => {
    const marked = kind === "phone" ? "+919800000099" : value;
    return {value: marked, recordId: require("../../lib/platform/records/testRecords.js").testRecordId(kind, marked)};
  },
  crossPathsInvitations: () => ({senderUid: world.PEOPLE.owner, recipientUid: world.PEOPLE.guest,
    participantIds: [world.PEOPLE.owner, world.PEOPLE.guest], pairHoldId: world.idFor("holdId"), invalidationReason: null}),
  crossPathsPairHolds: () => ({requesterUid: world.PEOPLE.owner, attendeeUid: world.PEOPLE.guest,
    participantIds: [world.PEOPLE.owner, world.PEOPLE.guest]}),
  // A paid place the host refunded when they cancelled the event.
  guestPayments: (now, {purpose, routing, createdAt}) => purpose !== "publicEvent" ? {} : {status: "refunded",
    receipt: PAYMENT_ID, admissionReceiptId: `public_paid_${PAYMENT_ID}`, guestNames: undefined, memberPlaceCount: undefined, guestUnitAmountPaise: undefined,
    checkoutExpiresAt: {...createdAt, _seconds: createdAt._seconds + 900},
    routing: {...routing, purpose: "eventAdmission", checkoutKey: "rzp_test_sample0000001"}},
  // Nobody is being handed over to another group.
  // An entry names what it lists.
  hostResponseSummaries: (now, {kind, summaryId, row}, id) => ({row: {...row, entryId: `${kind}:${summaryId ?? id}`}}),
  hostEventMembershipViews: (now, {view}) => ({view: {...view, transfer: null, freshness: "current"}}),
  // Two records of one person.
  hostContactMergeCandidateViews: (now, {organizerId, contactIds: [first], contacts}) => ({candidateId:
    require("../../lib/domain/audience/organizerContactMergeReview.js").organizerContactMergeCandidateId(organizerId, [first, SECOND_CONTACT]), contactIds: [first, SECOND_CONTACT],
    contacts: contacts.map((contact, at) => at ? {...contact, contactId: SECOND_CONTACT} : contact)}),
  // The owner and a guest, talking.
  matches: () => ({user1Id: world.PEOPLE.owner, user2Id: world.PEOPLE.guest, participantIds: [world.PEOPLE.owner, world.PEOPLE.guest]}),
  messages: () => ({senderId: world.PEOPLE.guest}),
  programResourceViews: (now, {kind, resourceId}) => ({resourceId: resourceId === world.idFor("resourceId") ? world.idFor(`${kind}Id`) : resourceId}),
  // A row of the guest list is one guest, household or group, and has only that.
  programGuestDirectoryViews: (now, {kind, guest, household, group}) => ({sourceId: world.idFor(`${kind}Id`),
    guest: kind === "guest" ? guest : null, household: kind === "household" ? household : null, group: kind === "group" ? group : null}),
  eventRehearsalHostViews: (now, {sessionId, view}) => ({view: {...view, session: {...view.session, id: sessionId}}}),
  // One person has one place in an event: the guest's is registered.
  eventAttendees: (now, {linkedUid}) => linkedUid === world.PEOPLE.guest ? {status: "registered"} : {},
  // A claimed organizer in a city that is open.
  organizers: (now, {claim, ownership, publicPage}) => ({location: "in-indore", supplyCapabilities: undefined, ...REAL,
    ...(publicPage && {publicPage: {...publicPage, slug: "sample-organizer"}}),
    claim: {...claim, state: "claimed"},
    ownership: {...ownership, state: "claimed"}}),
  // Where a guest's details came from is recorded once every guest is here, below.
  programGuests: () => ({fieldSelections: undefined, fieldConflicts: undefined, membershipSelections: undefined,
    membershipSuggestions: undefined}),
  programRoomBlocks: (now, {startsAt}) => ({totalRooms: 40, endsAt: nights(startsAt)}),
  programStays: (now, {startsAt}) => ({endsAt: nights(startsAt)}),
  // Its cover is in its own folder.
  organizerPrograms: (now, plain, id) => cover(plain, id),
  programLodgingWorkflows: (now, {workflow}) => ({workflow: {...workflow, approvedProposalId: null, confirmedHotelIds: [], guestPublishedProposalId: null}}),
  agentOAuthClients: () => ({clientName: "Sample agent", redirectUris: ["https://agent.example.com/callback"]}),
  // An agent the owner connected, still allowed in.
  agentOAuthGrants: (now, {kind}) => kind === "refresh" && ({familyId: CONNECTION_ID, memberUid: world.PEOPLE.owner, used: false, revoked: false}),
  programDoorRows: () => ({rsvpStatus: "attending"}),
  programHotelRoomViews: () => ({overflow: false}),
  hostEventSetupViews: (now, {summary}) => ({summary: {...summary, canEditBasics: false, canChangeCity: false,
    publicationReadiness: {canPublishWhenFuture: true, missing: []},
    ...(summary.eventDetails && {eventDetails: {...summary.eventDetails, admissionTerms:
      {capacityLimit: 40, priceInPaise: 50_000, currency: "INR", cancellationPolicyId: "standard"}}}), setupDefaults: {...summary.setupDefaults,
    timezone: {...summary.setupDefaults.timezone, value: "Asia/Kolkata"}}}}),
  programDoorJournalViews: () => ({action: "checkIn"}),
  // A host someone may write to.
  organizerSalesAccounts: () => ({researchStatus: "qualified", suppressionStatus: "clear",
    mergedIntoOrganizerId: null, possibleDuplicateOf: null}),
  // The one kind of deal Admin offers first; drafting takes no free text here.
  salesOpportunities: () => ({motion: "first_workflow_pilot"}),
  salesContactRelationships: (now, {organizerId, contactId}) => ({relationshipId:
    require("../../lib/domain/sales/records.js").salesRelationshipId(organizerId, contactId)}),
  // A first message follows nothing.
  salesOutreachDrafts: (now, {sourceRequest: {priorActivityId: _, ...sourceRequest}}) => ({sourceRequest}),
  // Seven different factors whose weights add up to 100.
  salesIntelligencePolicies: () => ({version: "sample.v1", priorityBands: {high: 70, medium: 40},
    factors: [40, 10, 10, 10, 10, 10, 10].map((weight, at) =>
      ({id: `sample.factor.${at + 1}`, weight, claimKeys: ["identity"], maxAgeDays: 40}))}),
};

function records(options) {
  const {now, optional, timestamp} = options;
  const {built, refused} = world.records(options);
  const placed = new Map();
  const place = ({path: given, contract, plain: first}) => {
    const plain = oneName(first);
    Object.assign(plain, FACTS[contract.collection]?.(now, plain, given.split("/")[1]));
    for (const [key, value] of Object.entries(plain)) if (value === undefined) delete plain[key];
    const name = (NAMED[contract.title] ?? NAMED[contract.collection])?.(plain, given.split("/")[1]);
    const path = name ? `${contract.collection}/${name}` : given;
    const wrong = failures(contract.schema, plain);
    if (wrong.length) refused.push(`${path}: ${wrong[0].instancePath} ${wrong[0].message}`);
    else placed.set(path, {path, contract, plain, data: world.hydrate(plain, timestamp)});
  };

  for (const {path, contract, plain} of built) {
    // A record sits under the id it carries, or the id the code looks it up by.
    const [collection, id, ...rest] = path.split("/");
    const param = /\/\{(\w+)\}$/u.exec(contract.path)?.[1];
    if (rest.length || !param) {
      place({path, contract, plain});
      continue;
    }
    const known = world.bind(param, {type: "string"});
    const carried = typeof plain[param] === "string" && /^[\w.:-]+$/u.test(plain[param]) ? plain[param] : id;
    const next = known && known !== world.idFor(param) ? known : carried;
    if (param in plain) plain[param] = next;
    place({path: `${collection}/${next}`, contract, plain});
  }

  let number = 10;
  const another = (contract, id, given) => {
    let plain;
    try {
      plain = build(contract.schema, {optional, now, bind: (name, schema, at) =>
        at.length === 1 && name in given ? given[name] : world.bind(name, schema, at)});
    } catch {
      return;
    }
    const shown = contract.idField && plain[contract.idField];
    if (typeof shown === "string") {
      // The record repeats its own id inside what it shows.
      const own = JSON.parse(JSON.stringify(plain).replaceAll(JSON.stringify(shown), JSON.stringify(id)));
      plain = failures(contract.schema, own).length ? plain : own;
    }
    world.applyFacts(contract, plain, now, [...Object.keys(given), contract.idField]);
    if (!failures(contract.schema, plain).length) place({path: `${contract.collection}/${id}`, contract, plain});
  };
  for (const {path, contract, plain} of [...placed.values()]) {
    const [collection, id, ...rest] = path.split("/");
    if (rest.length || SHARED.test(collection) || BELONGS.test(contract.path)) continue;
    for (const key of STATUSES) {
      const values = contract.schema.properties?.[key]?.enum;
      if (!values || values.length < 2 || typeof values[0] !== "string") continue;
      for (const value of values.slice(0, 12)) {
        if (value === plain[key]) continue;
        number += 1;
        const next = `${id.slice(0, -String(number).length)}${number}`;
        another(contract, next, {[key]: value, ...(collection === "eventAttendees" ? {linkedUid: null} : {}),
          ...(collection === "programStays" ? {guestId: `guest0000000000${number}`} : {}),
          ...(collection === "eventStaffGrants" ? {uid: `staffPerson000000000${number}`} : {}),
          ...(collection === "programResourceViews" ?
          {resourceId: key === "kind" ? world.idFor(`${value}Id`) : next} : {})});
      }
    }
  }

  const contractOf = (collection) => world.recordContracts().find((contract) => contract.collection === collection);
  // The world leaves out suspensions; here someone else has one of each.
  const actions = contractOf("accountSafetyActions");
  const [kind, {enum: kinds}] = Object.entries(actions.schema.properties).find(([, part]) => part.enum?.length > 2);
  for (const value of kinds) {
    number += 1;
    another(actions, `safetyAction000000${number}`, {[kind]: value, targetUid: "suspendedPerson00001"});
  }
  // The rules let someone read an organizer only with a live grant under this id.
  for (const role of ["owner", "host"]) {
    const [scopeId, uid] = [world.idFor("organizerId"), world.PEOPLE[role]];
    another(contractOf("accessGrants"), `organizer__${scopeId}__${uid}`, {scopeType: "organizer", scopeId, organizerId: scopeId, uid,
      role: role === "owner" ? "owner" : "manager", status: "active", expiresAtMillis: null});
  }
  // Whoever invites a guest has a profile the guest can open.
  another(contractOf("publicProfiles"), world.PEOPLE.owner, {uid: world.PEOPLE.owner});
  // The program's creator holds every duty in it.
  const programId = world.idFor("programId");
  another(contractOf("accessGrants"), `program__${programId}__${world.PEOPLE.owner}`, {scopeType: "program", scopeId: programId,
    organizerId: world.idFor("organizerId"), uid: world.PEOPLE.owner, role: "owner", status: "active", activeFromMillis: 0, expiresAtMillis: null});
  another(contractOf("programAccessViews"), `${programId}__${world.PEOPLE.owner}`, {programId, uid: world.PEOPLE.owner,
    ownerUid: world.PEOPLE.owner, role: "manager", status: "active", activeFromMillis: 0, expiresAtMillis: null, organizerManager: true});
  // A message the program plans before one of its functions, still a draft.
  const momentId = world.idFor("programMomentId");
  const planned = {momentId, scope: {kind: "program", programId}, name: "Sangeet starts soon", sense: "audience",
    initiation: {kind: "anchored", anchorKind: "functionStart", anchorId: world.idFor("functionId"), offsetMinutes: -120},
    audience: {kind: "households", rsvpPendingOnly: false}, action: {kind: "sendTemplate",
      connectionId: world.idFor("connectionId"), templateId: "program_function_starting", variables: {}},
    status: "draft", approval: null, origin: "organizer", revision: 1};
  another(contractOf("organizerMoments"), momentId, {...planned, scopeKind: "program", scopeId: programId});
  another(contractOf("organizerMomentViews"), momentId, {momentId, scopeKind: "program", scopeId: programId, programId, eventId: null,
    moment: planned, plan: {anchor: {kind: "function", id: world.idFor("functionId")}, sentCount: 0, nextRunAtMillis: null}});
  // Every guest at the event has their own place in its groups and counts.
  const first = world.idFor("attendeeId");
  const guests = [...placed.values()].filter(({path}) => path.startsWith("eventAttendees/")).map(({path}) => path.split("/")[1]);
  for (const kind of ["hostEventMembershipViews", "hostEventAccountabilityViews"]) {
    const own = [...placed.values()].find(({contract, plain}) => contract.collection === kind && plain.attendeeId === first);
    for (const guest of guests) {
      if (guest !== first) place({...own, plain: JSON.parse(JSON.stringify(own.plain).replaceAll(first, guest))});
    }
  }
  // Whoever waits for a room has none yet.
  const rooms = [...placed.values()].find(({contract}) => contract.collection === "programHotelRoomViews");
  another(contractOf("programGuests"), ROOMLESS, {});
  if (rooms) {
    place({...rooms, plain: {...rooms.plain, unplacedGuests: rooms.plain.unplacedGuests.map((guest) =>
      ({...guest, guestId: ROOMLESS}))}});
  }
  // Every form listed is a form.
  for (const {plain} of [...placed.values()].filter(({contract}) => contract.collection === "hostFormSummaries")) {
    if (placed.has(`organizerForms/${plain.formId}`)) continue;
    another(contractOf("organizerForms"), plain.formId, {status: plain.status});
    another(contractOf("hostFormEditorViews"), plain.formId, {});
    // Each form has a published version of its own.
    const versionId = plain.formId.replace("form", "version").replace("000", "");
    for (const kind of ["hostFormSummaries", "organizerForms", "hostFormEditorViews"]) {
      const own = placed.get(`${kind}/${plain.formId}`);
      place({...own, plain: JSON.parse(JSON.stringify(own.plain).replaceAll(world.idFor("versionId"), versionId))});
    }
    for (const kind of ["hostFormVersionFilters", "hostFormAnalyticsViews", "organizerFormVersions"]) {
      if (contractOf(kind)) another(contractOf(kind), versionId, {formId: plain.formId});
    }
  }
  // Everyone staying has a room of their own at the hotel, set up as a planner would.
  const lodging = contractOf("programLodgingConfigs");
  const staying = [...placed.values()].filter(({contract, plain}) => contract.collection === "programStays" && plain.startsAt && plain.endsAt);
  const block = [...placed.values()].find(({contract}) => contract.collection === "programRoomBlocks")?.plain;
  if (block && staying.length) {
    const day = (at) => new Date(at._seconds * 1000).toISOString().slice(0, 10);
    const unit = (at) => ({party: `party00000000000${at + 10}`, room: `lodgingRoom0000000${at + 10}`, label: `${201 + at}`});
    for (const {plain} of staying) if (!placed.has(`programGuests/${plain.guestId}`)) another(contractOf("programGuests"), plain.guestId, {});
    staying.forEach(({contract, path, plain}, at) => place({contract, path, plain: {...plain, hotelId: block.hotelId,
      roomBlockId: world.idFor("roomBlockId"), lodgingPartyId: unit(at).party, lodgingInventoryId: unit(at).room, roomLabel: unit(at).label}}));
    another(lodging, programId, {demand: staying.map(({plain}) => ({guestId: plain.guestId, beds: 1, requiredFeatures: [],
      startsAtMillis: plain.startsAt._seconds * 1000, endsAtMillis: plain.endsAt._seconds * 1000})),
    parties: staying.map(({plain}, at) => ({id: unit(at).party, guestIds: [plain.guestId], confirmed: true, priority: 0,
      requiredRoomType: null, pin: null})),
    groupParents: [], rooms: staying.map((stay, at) => ({id: unit(at).room, hotelId: block.hotelId, zoneId: "zone0000000000000001",
      building: null, floor: "2", wing: null, roomType: block.roomType, beds: 1, maxOccupants: 1, verifiedFeatures: [],
      resourceIds: [unit(at).room], position: null})),
    inventory: staying.map((stay, at) => ({id: unit(at).room, contractId: world.idFor("roomBlockId"), physicalRoomId: unit(at).room,
      provisional: null, availability: [{arrival: day(block.startsAt), departure: day(block.endsAt)}]})),
    labels: staying.map((stay, at) => ({inventoryId: unit(at).room, roomLabel: unit(at).label}))});
  }
  // The hotel's page shows the rooms as they are held, so a save sends back what is there.
  if (block && rooms) {
    const page = placed.get(rooms.path);
    const total = block.totalRooms;
    place({...page, plain: {...page.plain, roomBlocks: page.plain.roomBlocks.map((row) =>
      (row.roomBlockId !== world.idFor("roomBlockId") ? row : {...row, label: block.label, roomType: block.roomType,
        totalRooms: total, assignedCount: staying.length, remainingRooms: total - staying.length,
        maxOccupantsPerRoom: block.maxOccupantsPerRoom ?? 1, heldForGroupIds: block.heldForGroupIds,
        startsAtMillis: block.startsAt._seconds * 1000, endsAtMillis: block.endsAt._seconds * 1000,
        revision: block.revision}))}});
  }
  // A guest is listed only while each detail has a record of where it came from: here, someone typed it.
  const {planWorkspaceFieldWrite, programGuestFieldContext} = require("../../lib/domain/programmes/workspaces/workspaceFieldAuthority.js");
  for (const guest of [...placed.values()].filter(({contract}) => contract.collection === "programGuests")) {
    const {plain} = guest;
    const guestId = guest.path.split("/")[1];
    const {displayName, phoneE164 = null, email = null} = plain;
    const typed = planWorkspaceFieldWrite({context: programGuestFieldContext(plain.programId, plain.organizerId, guestId, plain),
      previous: {displayName: null, phoneE164: null, email: null}, supplied: {displayName, phoneE164, email},
      source: {sourceKind: "manualEntry", sourceId: guestId, sourceVersion: plain.revision, actorUid: world.PEOPLE.owner,
        observedAtMillis: now.getTime()}});
    for (const {id, data} of typed.assertions) {
      place({path: `workspaceFieldAssertions/${id}`, contract: contractOf("workspaceFieldAssertions"), plain: data});
    }
    const known = {...plain, fieldSelections: typed.fieldSelections};
    placed.set(guest.path, {...guest, plain: known, data: world.hydrate(known, timestamp)});
  }
  // The dashboard links each claim to the inbox item it is decided from.
  for (const path of [...placed.keys()]) {
    const [collection, id] = path.split("/");
    if (collection === "organizerClaimRequests") {
      another(contractOf("adminInboxItems"), `claim-${id}`, {type: "claim", sourceKind: "organizerClaimRequest", sourceId: id, sourcePath: path});
    }
  }
  return {built: [...placed.values()], refused};
}
