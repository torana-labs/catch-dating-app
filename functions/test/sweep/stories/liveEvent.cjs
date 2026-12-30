"use strict";

// The night itself: doors, check-in, groups, chat and what guests are asked after.

const {ORGANIZER, newId} = require("./common.cjs");
const {PHONES} = require("../world.cjs");

const MINUTE = 60000;
const PLACE = {name: "Sample Hall", address: "1 Sample Road", placeId: null, latitude: 22.72, longitude: 75.86, notes: null};
const ROUTE = {version: 2, movementMode: "walk", routeShape: "pointToPoint", groupStrategy: "together", stopCadence: "hostedStops", stopKinds: ["venue", "regroup"], roleKinds: ["routeLead", "sweep"],
  liveTrackingPolicy: {mode: "hostOnly", staleAfterSeconds: 60, retentionMinutes: 60}};
const SMS_SENDER = "catch-event-sms";
const TERMS = "event-runtime-v1";

/** A free, open event starting in a few minutes, as the owner makes it. */
async function openEvent({step}, {startsIn = 5, format, modules = [], structure, ...rest} = {}) {
  const starts = Math.ceil(Date.now() / MINUTE) * MINUTE + startsIn * MINUTE;
  const {eventId} = await step("createEvent", "owner", {name: "Sample Night", organizerId: ORGANIZER, startTimeMillis: starts, endTimeMillis: starts + 120 * MINUTE,
    meetingPoint: PLACE.name, meetingLocation: PLACE, startingPointLat: PLACE.latitude, startingPointLng: PLACE.longitude, distanceKm: 0, pace: "easy",
    capacityLimit: 20, description: "An evening to meet people.", priceInPaise: 0, currency: "INR", eventFormat: {version: 1, ...format},
    eventSuccessDefaults: {enabled: true, selectedModuleIds: modules, moduleSelectionConfigured: true, ...(structure && {structureConfig: structure})}, ...rest});
  return eventId;
}

/** The code on the host's screen right now. */
const hostCode = async ({step}, eventId) => (await step("createEventVenueSession", "owner", {eventId})).venueSessionToken;

/** Someone's place on the guest list. */
async function placeOf({db}, eventId, uid) {
  const [place] = (await db.collection("eventAttendees").where("eventId", "==", eventId).where("linkedUid", "==", uid).get()).docs;
  return place;
}

/** Saves the event's setup as the host's setup screen does. */
async function setUp({step, db}, eventId, structureConfig, settings) {
  const {updatedAt, playbookId} = (await db.doc(`eventSuccessPlans/${eventId}`).get()).data();
  await step("saveEventSuccessPlanSetup", "owner", {eventId, expectedUpdatedAtMicros: updatedAt.seconds * 1e6 + updatedAt.nanoseconds / 1000, setup: {playbookId, selectedModuleIds: ["micro_pods"],
    targetAttendeeCount: 20, structureConfig, hostGoal: "Everyone plays.", wingmanRequestsEnabled: false, contextualOpenersEnabled: true, compatibilityAffectsRanking: false,
    questionnaireConfig: {templateId: "social_mixer_basic"}, conversationGraphConsentMode: "optIn", attendeePrompt: null, ...settings}});
}

/** Moves the event so it ended some minutes ago; nobody can wait two hours. */
async function endEvent({db, put, stamp}, eventId, minutesAgo = 20) {
  const event = (await db.doc(`events/${eventId}`).get()).data();
  const ends = Date.now() - minutesAgo * MINUTE;
  await put(`events/${eventId}`, {...event, startTime: stamp(new Date(ends - 120 * MINUTE)), endTime: stamp(new Date(ends))});
}

/** A list the host watches, brought up to date as its trigger would. */
async function shown({lib, db, backstage}, file, reconcile, path) {
  await backstage(() => lib(`surfaces/host/hostReadModels/${file}.js`)[reconcile](db, path.split("/")[1]));
  return (await db.doc(path).get()).data();
}

/** Turns on texts to latecomers through the platform's own number. */
async function textLatecomers({step, lib, db, put}, {context, groupId, setting}) {
  const {smsBudgetId, smsBudgetScopes} = lib("domain/live/eventSuccess/operations/smsDispatchStore.js");
  const {smsCollections} = lib("domain/live/eventSuccess/operations/smsPermissionRecords.js");
  const now = Date.now();
  const [sample] = (await db.collection(smsCollections.senders).where("status", "==", "ready").get()).docs;
  await put(`${smsCollections.senders}/${SMS_SENDER}`, {...sample.data(), senderId: SMS_SENDER});
  for (const scope of smsBudgetScopes(context, now)) {
    const budgetId = smsBudgetId(SMS_SENDER, scope);
    const startsAt = scope.kind === "senderDay" ? Date.parse(`${scope.day}T00:00:00+05:30`) : now - 1000;
    await put(`${smsCollections.budgets}/${budgetId}`, {schemaVersion: 1, channel: "sms", budgetId, revision: 1, senderId: SMS_SENDER, scope, status: "active", approvalId: "sample-spending", currency: "INR",
      limitMicros: 10_000_000, chargedMicros: 0, startsAt, endsAt: startsAt + 24 * 60 * MINUTE, updatedAt: now});
  }
  await step("setEventAssistanceSetting", "owner", {context, groupId, workflowKind: "lateJoin", requestId: newId("setting"), expectedRevision: setting.ownRevision, expectedSourceHash: setting.sourceHash,
    preference: {kind: "configured", template: {...setting.suggested, setting: {...setting.suggested.setting, authority: "executeWithinPolicy"}}}});
  const {view} = await step("getEventAssistanceRuntimeConfig", "owner", {context});
  const options = {routes: [{routeId: "catchEventSms", senderId: SMS_SENDER}], responseDeadline: null, deliveryPolicy: {maxAttempts: 3, maxAttemptsPerRoute: 3, minimumRetrySeconds: 60}};
  const {view: {revision, runtime}} = await step("setEventAssistanceRuntimeConfig", "owner", {context, requestId: newId("automation"), expectedRevision: view.revision, expectedSourceHash: view.sourceHash,
    command: {kind: "configure", configuration: {options, expiresAt: view.eventEnd, maxEvaluations: 100}}});
  return {...options, runtimeBinding: {runtimeId: runtime.runtimeId, revision}};
}

/** Adds a guest to that work, as the background run over the list does. */
const enroll = ({lib, db, backstage}, context, attendeeId, {runtimeBinding}) =>
  backstage(() => new (lib("domain/live/eventSuccess/operations/liveEnrollmentStore.js").LiveAssistanceEnrollmentStore)(db).ensure(context, attendeeId, runtimeBinding));

/** A run in two pace groups with guests on its list, all at the door. */
async function runInGroups(t) {
  const {step, db, PEOPLE} = t;
  const routePlan = {...ROUTE, movementMode: "run", routeShape: "loop", groupStrategy: "paceGroups", stopKinds: ["regroup"], roleKinds: ["pacer", "sweep"],
    path: [{latitude: 22.72, longitude: 75.86}, {latitude: 22.73, longitude: 75.86}], paceGroups: ["easy", "fast"].map((id, sortOrder) => ({id, label: id, sortOrder}))};
  const stop = (id, offsetMinutes) => ({id, kind: "stop", offsetMinutes, durationMinutes: 5, title: `Stop ${id}`, description: null, location: PLACE});
  const eventId = await openEvent(t, {startsIn: 1, format: {activityKind: "socialRun", interactionModel: "pacePods", activityDetails: {routePlan}}, itinerary: [stop("one", 10), stop("two", 60)]});
  const context = {mode: "live", eventId, organizerId: ORGANIZER};
  for (const person of ["guest", "stranger"]) await step("signUpForFreeEvent", person, {eventId});
  const planRef = db.doc(`eventSuccessPlans/${eventId}`);
  await step("controlEventSuccessLive", "owner", {eventId, action: "setActiveStep", activeStepIndex: 0, expectedRevision: (await planRef.get()).data().liveControlRevision ?? 0});
  return {eventId, context, guest: await placeOf(t, eventId, PEOPLE.guest), stranger: await placeOf(t, eventId, PEOPLE.stranger)};
}

/** A crawl that is under way, two guests still on their way. */
async function openCrawl(t) {
  const {step, db, PEOPLE} = t;
  const stop = (id, offsetMinutes) => ({id, kind: "stop", offsetMinutes, durationMinutes: 40, title: `Stop ${id}`, description: null, location: PLACE});
  const eventId = await openEvent(t, {startsIn: 1, format: {activityKind: "barCrawl", interactionModel: "routeStops", activityDetails: {routePlan: ROUTE}}, itinerary: [stop("first", 0), stop("second", 50)]});
  for (const person of ["guest", "stranger"]) await step("signUpForFreeEvent", person, {eventId});
  await step("controlEventSuccessLive", "owner", {eventId, action: "setActiveStep", activeStepIndex: 0, expectedRevision: (await db.doc(`eventSuccessPlans/${eventId}`).get()).data().liveControlRevision ?? 0});
  return {eventId, context: {mode: "live", eventId, organizerId: ORGANIZER}, guest: await placeOf(t, eventId, PEOPLE.guest), stranger: await placeOf(t, eventId, PEOPLE.stranger)};
}

/** What the live console shows, which background work keeps up to date. */
const consoleOf = ({lib, db, PEOPLE}) => {
  const see = (file, name) => async (scope, uid = PEOPLE.owner) => (await new (lib(`domain/live/eventSuccess/operations/${file}.js`)[name])(db).get(uid, scope)).view;
  return {progress: see("groupProgressStore", "EventGroupProgressStore"), setting: see("policySettingsStore", "EventAssistanceSettingsStore"),
    membership: see("membershipStore", "EventMembershipStore"), checkpoint: see("checkpointStore", "EventCheckpointStore"), accountability: see("accountabilityStore", "EventAccountabilityStore")};
};

module.exports = {
  "a guest who booked is ticked off at the door, and the event opens for them": async (t) => {
    const {step, db, PEOPLE, check} = t;
    const eventId = await openEvent(t, {format: {activityKind: "singlesMixer", interactionModel: "freeFormMixer"}, modules: ["wingman_requests"]});
    await step("signUpForFreeEvent", "guest", {eventId});
    const place = await placeOf(t, eventId, PEOPLE.guest);
    const counted = async () => (await db.doc(`events/${eventId}`).get()).data().checkedInCount;
    const booking = async () => (await db.doc(`eventBookings/${eventId}_${PEOPLE.guest}`).get()).data().status;
    const tick = async (desiredCheckedIn) => await step("setEventAttendeeAttendance", "owner", {eventId, attendeeId: place.id, desiredCheckedIn,
      expectedRevision: (await place.ref.get()).data().attendanceRevision, clientOperationId: newId("door-check-in")});
    await tick(true);
    check(await booking() === "attended", "the booking still says the guest has not arrived");
    await step("heartbeatEventSuccessPresence", "guest", {eventId, surface: "flutter"});
    // Scanning the code as well must not count them twice.
    await step("selfCheckInAttendance", "guest", {eventId, venueSessionToken: await hostCode(t, eventId)});
    check(await counted() === 1, `one guest came and ${await counted()} are counted`);
    await tick(false);
    check(await booking() === "signedUp" && await counted() === 0, "undoing the check-in left the guest checked in");
  },
  "guests arrive, meet and say who they talked to": async (t) => {
    const {step, db, PEOPLE} = t;
    const eventId = await openEvent(t, {format: {activityKind: "singlesMixer", interactionModel: "freeFormMixer"},
      modules: ["micro_pods", "wingman_requests", "decomposed_feedback", "compatibility_questionnaire"]});
    const {runtimeAccess: {publicRuntimeId}} = (await db.doc(`events/${eventId}`).get()).data();
    await step("importEventAttendees", "owner", {eventId, importKey: newId("import"), fileName: "guests.csv", format: "csv",
      rows: [{rowId: "1", displayName: "Sample Guest", phone: PHONES.guest, status: "registered"}, {rowId: "2", displayName: "Another Guest", phone: "+919800000021", status: "registered"}]});
    for (const person of ["stranger", "staff"]) await step("signUpForFreeEvent", person, {eventId});

    // A guest from the host's list uses the event's web page.
    await step("claimEventRuntimeAccess", "guest", {publicRuntimeId, displayName: "Sample Guest", runtimeTermsVersion: TERMS});
    await step("submitEventRuntimeProfile", "guest", {publicRuntimeId, runtimeTermsVersion: TERMS, sensitiveDataTermsVersion: "event-sensitive-v1", saveAsCatchPrefill: false,
      fields: {displayName: "Sample Guest", questionnaireAnswerIds: ["quiet_corner"]}});
    const {caseId} = await step("requestEventRuntimeHostHelp", "guest", {publicRuntimeId, requestId: newId("help"), category: "accessibility", venueSessionToken: await hostCode(t, eventId)});
    await step("checkInEventRuntime", "guest", {publicRuntimeId, venueSessionToken: await hostCode(t, eventId)});
    const {view: help} = await shown(t, "eventCaseViewStore", "reconcileEventCaseView", `hostEventCaseViews/${caseId}`);
    await step("resolveEventAssistanceCase", "owner", {expectedSourceHash: help.sourceHash, command: {kind: "resolveAssistance", context: {mode: "live", eventId, organizerId: ORGANIZER}, eventId, operationId: newId("help-done"),
      payload: {caseId, expectedRevision: help.revision, outcome: "resolved", owner: PEOPLE.owner}}});
    // Two who booked scan in the app; the host ticks off the last by mistake.
    for (const person of ["stranger", "staff"]) await step("selfCheckInAttendance", person, {eventId, venueSessionToken: await hostCode(t, eventId)});
    const [other] = (await db.collection("eventAttendees").where("eventId", "==", eventId).where("displayName", "==", "Another Guest").get()).docs;
    await step("markEventAttendeeAttendance", "owner", {eventId, attendeeId: other.id});
    const {attendanceRevision} = (await other.ref.get()).data();
    await step("setEventAttendeeAttendance", "owner", {eventId, attendeeId: other.id, desiredCheckedIn: false, expectedRevision: attendanceRevision, clientOperationId: newId("undo-check-in")});

    await step("heartbeatEventSuccessPresence", "guest", {eventId, surface: "web"});
    const {candidates} = await step("fetchEventSuccessWingmanCandidates", "guest", {eventId});
    await step("submitEventSuccessWingmanRequest", "guest", {eventId, targetUid: candidates[0].uid, note: "We both like chess."});
    await step("generateEventSuccessPods", "owner", {eventId});

    await endEvent(t, eventId);
    await step("getEventSuccessConversationGraph", "guest", {eventId});
    await step("submitEventSuccessConversationGraph", "guest", {eventId, selectedUids: [PEOPLE.stranger], skipped: false});
    // The one who never came.
    const scope = {context: {mode: "live", eventId, organizerId: ORGANIZER}, attendeeId: other.id};
    const {view} = await step("getEventAttendanceDisposition", "owner", scope);
    await step("recordEventNoShow", "owner", {expectedSourceHash: view.sourceHash, command: {kind: "recordNoShow", context: scope.context, eventId, operationId: newId("no-show"),
      payload: {attendeeId: other.id, expectedAttendanceRevision: view.attendance.revision, expectedDispositionRevision: view.disposition.revision,
        decision: {kind: "record", evidence: {kind: "hostConfirmed"}}}}});
  },
  "a host sets up rounds and pairs people": async (t) => {
    const {step, db, PEOPLE} = t;
    const structure = {unitKind: "pairs", unitSize: 2, unitCount: null, rotationIntervalMinutes: 15, revealCountdownSeconds: 10};
    const eventId = await openEvent(t, {startsIn: 8, format: {activityKind: "singlesMixer", interactionModel: "pairedRotations"}, modules: ["guided_rotations"], structure});
    const planRef = db.doc(`eventSuccessPlans/${eventId}`);
    const {updatedAt, playbookId} = (await planRef.get()).data();
    await step("saveEventSuccessPlanSetup", "owner", {eventId, expectedUpdatedAtMicros: updatedAt.seconds * 1e6 + updatedAt.nanoseconds / 1000, setup: {playbookId, selectedModuleIds: ["guided_rotations"],
      targetAttendeeCount: 20, structureConfig: structure, hostGoal: "Everyone meets three people.", wingmanRequestsEnabled: false, contextualOpenersEnabled: true, compatibilityAffectsRanking: false,
      questionnaireConfig: {templateId: "social_mixer_basic"}, conversationGraphConsentMode: "optIn", attendeePrompt: null}});
    const pair = ["guest", "stranger"];
    for (const person of pair) await step("signUpForFreeEvent", person, {eventId});
    for (const person of pair) await step("selfCheckInAttendance", person, {eventId, venueSessionToken: await hostCode(t, eventId)});
    await step("generateEventSuccessRotations", "owner", {eventId, expectedRevision: (await planRef.get()).data().liveControlRevision ?? 0});
    const {liveControlRevision = 0} = (await planRef.get()).data();
    await step("overrideEventSuccessRotations", "owner", {eventId, expectedRevision: liveControlRevision, rounds: [{roundIndex: 0, pairings: [{uidA: PEOPLE.guest, uidB: PEOPLE.stranger}]}]});
  },
  "two guests sign up as a pair and stay together": async (t) => {
    const {step, db, PEOPLE} = t;
    const structure = {unitKind: "pairs", unitSize: 2, unitCount: null, revealCountdownSeconds: 10};
    const eventId = await openEvent(t, {startsIn: 60, format: {activityKind: "openActivity", interactionModel: "teamRotations"}, modules: ["micro_pods"], structure});
    await setUp(t, eventId, structure, {entry: {kind: "pair", minMembers: 2, maxMembers: 2, placeSolo: true}});
    for (const person of ["guest", "stranger"]) await step("signUpForFreeEvent", person, {eventId});
    const {mine: {entryId}} = await step("manageEventEntry", "guest", {eventId, action: "start", name: "Juniper"});
    await step("manageEventEntry", "stranger", {eventId, action: "view", entryId});
    const {mine} = await step("manageEventEntry", "stranger", {eventId, action: "join", entryId});
    if (mine.memberNames.length !== 2) throw new Error("Both people should be in the pair.");
    await step("generateEventSuccessPods", "owner", {eventId});
    const {peerUids} = (await db.doc(`eventSuccessAssignments/${eventId}_micro_pods_${PEOPLE.guest}`).get()).data();
    if (peerUids.join() !== PEOPLE.stranger) throw new Error("The pair should be in one group.");
    await step("manageEventEntry", "stranger", {eventId, action: "leave"});
  },
  "two guests play a knockout and agree on the score": async (t) => {
    const {step, db} = t;
    const structure = {unitKind: "pods", unitSize: 4, unitCount: null, revealCountdownSeconds: 10, resourceCapacity: {concurrentUnits: 1, resourceLabelId: "court", seatsPerUnit: null}};
    const eventId = await openEvent(t, {format: {activityKind: "openActivity", interactionModel: "teamRotations"}, modules: ["micro_pods"], structure});
    await setUp(t, eventId, structure, {entry: {kind: "person", minMembers: 1, maxMembers: 1, placeSolo: true},
      progression: {kind: "knockout", thirdPlace: false, matchMinutes: 20, changeoverMinutes: 5}, result: {kind: "match", allowDraw: false}});
    for (const person of ["guest", "stranger"]) await step("signUpForFreeEvent", person, {eventId});
    const contestId = "knockout-0-0";
    for (const action of ["draw", "show"]) await step("manageEventContests", "owner", {eventId, action});
    const {playing} = await step("manageEventEntry", "guest", {eventId, action: "view"});
    if (playing.length !== 1) throw new Error("The guest should see who they play as.");
    const {token} = await step("manageEventScreenLink", "owner", {eventId, action: "turnOn"});
    const {board} = await step("getEventScreen", "nobody", {eventId, token});
    if (board.contests.length !== 1) throw new Error("The big screen should show the match.");
    await step("manageEventScreenLink", "owner", {eventId, action: "turnOff"});
    const sideEntryIds = (await db.doc(`eventContests/${eventId}`).get()).data().contests[0].sides.map(({entryId}) => entryId);
    await step("manageEventContests", "owner", {eventId, action: "call", contestId, sideEntryIds});
    for (const person of ["guest", "stranger"]) await step("reportEventContestResult", person, {eventId, contestId, sideEntryIds, scores: [11, 7]});
    const {contests, placings} = (await db.doc(`eventContests/${eventId}`).get()).data();
    if (contests[0].status !== "final" || placings[0].place !== 1) throw new Error("The match should have a winner.");
  },
  "a judge marks a stage turn and the host reveals it": async (t) => {
    const {step, db} = t;
    const structure = {unitKind: "pods", unitSize: 4, unitCount: null, revealCountdownSeconds: 10};
    const eventId = await openEvent(t, {format: {activityKind: "openActivity", interactionModel: "teamRotations"}, modules: ["micro_pods"], structure});
    await setUp(t, eventId, structure, {entry: {kind: "person", minMembers: 1, maxMembers: 1, placeSolo: true},
      progression: {kind: "turns", turnMinutes: 5, changeoverMinutes: 1}, result: {kind: "judged", minimumMark: 1, maximumMark: 10}});
    await step("signUpForFreeEvent", "guest", {eventId});
    await step("grantEventStaff", "owner", {eventId, phoneNumber: PHONES.staff, expiresAtMillis: Date.now() + 90 * MINUTE, role: "judge"});
    await step("manageEventContests", "owner", {eventId, action: "draw"});
    const [{entryId}] = (await db.doc(`eventContests/${eventId}`).get()).data().entries;
    await step("manageEventContests", "owner", {eventId, action: "call", contestId: "turn-0", sideEntryIds: [entryId]});
    await step("saveEventContestMark", "staff", {eventId, entryId, mark: 8});
    await step("manageEventContests", "owner", {eventId, action: "reveal"});
    if ((await db.doc(`eventContests/${eventId}`).get()).data().contests[0].scores?.[0] !== 8) throw new Error("The revealed mark should be the judge's.");
  },
  "a crawl changes a stop and shares where it is": async (t) => {
    const {step, db} = t;
    const {eventId} = await openCrawl(t);
    const {liveControlRevision = 0} = (await db.doc(`eventSuccessPlans/${eventId}`).get()).data();
    await step("changeEventCrawlStop", "owner", {eventId, requestId: newId("crawl-stop"), expectedLiveControlRevision: liveControlRevision, stopId: "second",
      stop: {title: "Another Sample Hall", address: "2 Sample Road"}, message: "The second stop has moved."});
    await step("publishEventLivePosition", "owner", {eventId, sharing: true, latitude: PLACE.latitude, longitude: PLACE.longitude, accuracyMeters: 12, headingDegrees: null});
  },
  "a run leaves in groups and everyone is accounted for": async (t) => {
    const {step, PEOPLE} = t;
    const {eventId, context, guest} = await runInGroups(t);
    const see = consoleOf(t);
    const attendeeId = guest.id;
    const command = (kind, payload) => ({kind, context, eventId, operationId: newId(kind), payload});
    const send = (name, kind, {sourceHash}, payload, extra = {}) => step(name, "owner", {...extra, expectedSourceHash: sourceHash, command: command(kind, payload)});

    // Two people each look after a group.
    const crew = {easy: "staff", fast: "stranger"};
    for (const [groupId, person] of Object.entries(crew)) {
      const {view: duty} = await step("getEventAssistanceGroupStaff", "owner", {context, groupId, phoneNumber: PHONES[person]});
      await step("setEventAssistanceGroupStaff", "owner", {context, groupId, phoneNumber: PHONES[person], expectedUid: duty.uid, expectedRevision: duty.revision, expectedSourceHash: duty.sourceHash,
        requestId: newId("duty"), decision: {kind: "assign", duty: "pacer", expiresAtMillis: Date.now() + 60 * MINUTE}});
    }
    // Each opens the event and finds only the group they were given.
    for (const [groupId, person] of Object.entries(crew)) {
      const {groups} = await step("getEventGroupDuties", person, {context});
      if (groups.map((group) => group.groupId).join() !== groupId) throw new Error(`${person} should see only the ${groupId} group.`);
    }

    // Latecomers get told where to join.
    await enroll(t, context, attendeeId, await textLatecomers(t, {context, groupId: "easy", setting: await see.setting({context, groupId: "easy", workflowKind: "lateJoin"})}));

    // The guest sits out a while, then joins the easy group, then the fast one.
    const take = async (state, resumeAtUnit) => {
      const {view: part} = await step("getEventAssistanceParticipation", "owner", {context, attendeeId});
      await send("setEventAssistanceParticipation", "setParticipation", part, {attendeeId, episodeId: part.episodeId, expectedParticipationRevision: part.revision, state, resumeAtUnit});
    };
    await take("temporaryBreak", null);
    await take("active", null);
    const move = async (person, decision) => {
      const place = await see.membership({context, attendeeId}, PEOPLE[person]);
      return (await step("transferEventAssistanceGroup", person, {expectedSourceHash: place.sourceHash, command: command("transferGroup", {attendeeId, episodeId: place.episodeId,
        expectedMembershipRevision: place.revision, expectedParticipationRevision: place.participationRevision, decision})})).view;
    };
    await move("owner", {kind: "place", groupId: "easy"});
    const {transfer} = await move("staff", {kind: "propose", from: "easy", to: "fast", receivingOperatorId: PEOPLE.stranger, expiresAtMillis: Date.now() + 10 * MINUTE});
    await move("stranger", {kind: "accept", transferId: transfer.transferId});

    // They check in and set off, and someone must count them at the first stop.
    await step("setEventAttendeeAttendance", "owner", {eventId, attendeeId, desiredCheckedIn: true, expectedRevision: (await guest.ref.get()).data().attendanceRevision ?? 0, clientOperationId: newId("check-in-guest")});
    const scope = {context, groupId: "fast"};
    const ready = await see.progress(scope);
    const {selection} = await step("getEventAssistanceDepartureRoster", "owner", {...scope, attendeeIds: [attendeeId]});
    const {view: left} = await send("confirmEventAssistanceDeparture", "confirmDeparture", ready, {groupId: "fast", destination: ready.destinations[0].target,
      expectedProgressRevision: ready.revision, departureRoster: selection, checkpointRequest: {responsibleOperatorId: PEOPLE.stranger, dueAt: Date.now() + 20 * MINUTE}});
    const {destination: {checkpointId: stopId}} = left.progress;
    const at = {...scope, checkpointId: stopId, progressRevision: left.revision};
    let count = await see.checkpoint(at);
    await send("reassignEventAssistanceCheckpointReporter", "reassignCheckpointReporter", count.assignment, {groupId: "fast", checkpointId: stopId, expectedProgressRevision: at.progressRevision,
      expectedAssignmentRevision: count.assignment.revision, responsibleOperatorId: PEOPLE.owner, reason: "Shift handover"});
    count = await see.checkpoint(at);
    await send("recordEventAssistanceCheckpoint", "recordCheckpoint", count, {groupId: "fast", checkpointId: stopId, accountedFor: [], expectedProgressRevision: at.progressRevision,
      expectedCheckpointRevision: count.revision, correctionReason: null});
    // The guest went home; the host says so and closes the count.
    const missing = await see.accountability({...scope, attendeeId, checkpoint: {checkpointId: stopId, progressRevision: at.progressRevision}});
    await send("resolveEventAssistanceAccountability", "resolveAccountability", missing, {attendeeId, episodeId: missing.episodeId, disposition: "departed"}, {groupId: "fast", checkpoint: missing.checkpoint});
    const {closeout} = await see.checkpoint(at);
    await send("setEventAssistanceCheckpointCloseout", "setCheckpointCloseout", closeout, {groupId: "fast", checkpointId: stopId, expectedProgressRevision: at.progressRevision,
      expectedCloseoutRevision: closeout.revision, decision: "close", reason: "They told the host they left"});

    // The next stop is closed, so the group heads elsewhere.
    const now = await see.progress(scope);
    const other = now.destinations.find(({target}) => target.checkpointId !== stopId);
    await step("changeEventAssistanceRoute", "owner", {command: command("changeRoute", {routeRevision: now.revision, groupId: "fast", expectedSourceHash: now.sourceHash, alternativeId: other.alternativeId, decisionId: newId("decision")})});
  },
  "a late guest is told where to join, answers and stops the texts": async (t) => {
    const {step, db, lib, backstage} = t;
    const {eventId, context, guest, stranger} = await openCrawl(t);
    const see = consoleOf(t);
    const whole = {context, groupId: "event:whole"};
    const options = await textLatecomers(t, {...whole, setting: await see.setting({...whole, workflowKind: "lateJoin"})});
    const ready = await see.progress(whole);
    await step("confirmEventAssistanceDeparture", "owner", {expectedSourceHash: ready.sourceHash, command: {kind: "confirmDeparture", context, eventId, operationId: newId("departure"),
      payload: {groupId: "event:whole", destination: ready.destinations.find(({target}) => target.kind === "itineraryStop").target, expectedProgressRevision: ready.revision}}});

    // Both said yes to texts about tonight.
    const asked = (attendeeId) => ({eventId, attendeeId});
    for (const [person, place] of [["guest", guest], ["stranger", stranger]]) {
      const {view} = await step("getEventMessagePreference", person, {channel: "sms", request: asked(place.id)});
      await step("setEventMessagePreference", person, {channel: "sms", request: {...asked(place.id), requestId: newId("texts"), expectedRevision: view.revision, expectedReviewHash: view.reviewHash,
        decision: {kind: "grant", copyVersion: "catch-event-service-sms-v1"}}});
    }
    const tell = async (place) => {
      const {episodeId} = await enroll(t, context, place.id, options);
      const {LiveLateJoinPublisher} = lib("domain/live/eventSuccess/operations/liveLateJoinPublication.js");
      return backstage(() => new LiveLateJoinPublisher(db).publish({context, attendeeId: place.id, episodeId}, options));
    };
    const {messageId, thread} = await tell(guest);
    const {messageId: unsent} = await tell(stranger);

    // The text goes out; the number's own company is outside this world.
    const keys = {currentKeyId: "story-key", keyFor: () => Buffer.alloc(32, 9)};
    const {GuestAssistanceStore} = lib("domain/live/eventSuccess/operations/guestAssistanceStore.js");
    const link = await backstage(() => new GuestAssistanceStore(db).issueLink(thread.threadId, "story", keys));
    const {EventSmsWorker} = lib("domain/live/eventSuccess/operations/smsWorker.js");
    const {SmsDispatchStore} = lib("domain/live/eventSuccess/operations/smsDispatchStore.js");
    const credentials = {access: async () => ({schema: "catch.event-sms-credential/v1", senderId: SMS_SENDER, userid: "1234", password: "sample-password"})};
    const sent = await backstage(() => new EventSmsWorker(new SmsDispatchStore(db, SMS_SENDER, keys), credentials, {send: async () => ({kind: "accepted", providerMessageId: "sample-message-1"})}).dispatch(messageId, link.linkId));
    if (sent.kind !== "submitted") throw new Error(`The text was not sent: ${JSON.stringify(sent)}`);

    // They open it, ask for help, then want no more texts.
    const opened = {linkId: link.linkId, secret: link.secret};
    const update = await step("getEventAssistanceGuestView", "nobody", opened);
    const choice = update.choices.find(({label}) => /help/iu.test(label)) ?? update.choices[0];
    await step("submitEventAssistanceGuestChoice", "nobody", {...opened, intentId: update.intentId, intentRevision: update.intentRevision, expectedGuestRevision: update.guestRevision, choiceId: choice.choiceId, requestId: newId("reply")});
    const {view: texts} = await step("getEventMessageWithdrawal", "nobody", {channel: "sms", request: opened});
    await step("withdrawEventMessage", "nobody", {channel: "sms", request: {...opened, requestId: newId("stop"), expectedRevision: texts.revision}});

    // The host calls the other guest instead.
    const {view: delivery} = await shown(t, "eventDeliveryViewStore", "reconcileEventDeliveryView", `hostEventDeliveryViews/${unsent}`);
    await step("repairEventAssistanceDelivery", "owner", {expectedMessageRevision: delivery.revision, expectedReviewHash: delivery.reviewHash, command: {kind: "repairDelivery", context, eventId, operationId: newId("handoff"),
      payload: {deliveryId: unsent, action: "manualHandoff"}}});
  },
  "a room opens and guests talk before the night": async (t) => {
    const {step, PEOPLE} = t;
    const eventId = await openEvent(t, {startsIn: 600, format: {activityKind: "singlesMixer", interactionModel: "freeFormMixer"}});
    await step("signUpForFreeEvent", "guest", {eventId});
    const access = (person, action, expectedRevision) => step("updateEventChatAccess", person, {eventId, action, expectedRevision, expectedUid: PEOPLE[person], requestId: newId("room"), termsVersion: action === "join" ? "event-chat-v1" : null});
    const say = (person, text, replyToMessageId = null) => step("sendEventChatMessage", person, {eventId, text, replyToMessageId, expectedUid: PEOPLE[person], requestId: newId("said")});
    const act = (person, messageId, action, rest) => step("actOnEventChatMessage", person, {eventId, messageId, action, reasonCode: null, expectedUid: PEOPLE[person], requestId: newId("chat-action"), ...rest});
    await access("owner", "open", 0);
    await access("owner", "join", 0);
    await access("guest", "join", 0);
    const hello = await say("owner", "Welcome everyone. Doors open at seven.");
    const reply = await say("guest", "See you there", hello.messageId);
    await step("setEventChatReaction", "guest", {eventId, messageId: hello.messageId, reaction: "love", expectedRevision: 0, expectedUid: PEOPLE.guest, requestId: newId("reaction")});
    const {messages} = await step("listEventChatMessages", "guest", {eventId, beforeSequence: null, limit: 30});
    if (messages.length !== 2 || messages[1].myReaction !== "love") throw new Error(`The room does not show what was said: ${JSON.stringify(messages)}`);
    await step("listEventChatParticipants", "guest", {eventId, cursor: null, limit: 10, expectedUid: PEOPLE.guest});
    await step("getEventChatProfile", "owner", {eventId, participantUid: PEOPLE.guest, expectedUid: PEOPLE.owner});
    await act("guest", hello.messageId, "report", {reasonCode: "other"});
    await act("owner", reply.messageId, "remove", {});
  },
  "a host rehearses the night with practice guests": async ({step}) => {
    const {sessionId} = await step("createEventRehearsal", "owner", {organizerId: ORGANIZER, sourceEventId: null, scenarioId: "lateAndNoShow", seed: 7, actorCount: 12, startImmediately: true});
    let room = await step("getEventRehearsalBootstrap", "owner", {sessionId});
    const next = async (name, rest) => {
      room = await step(name, "owner", {sessionId, expectedRevision: room.session.runtimeRevision, clientActionId: newId("host"), ...rest});
    };
    const early = room.actors.find(({attendanceStatus}) => attendanceStatus !== "checkedIn") ?? room.actors[0];
    await next("controlEventRehearsal", {action: "advanceClock", minutes: 5});
    await next("injectEventRehearsalBehavior", {actorId: early.actorId, behavior: "arrive", faultId: "none"});
    await next("controlEventRehearsalSpatial", {actorId: early.actorId, action: "reassign", destinationUnitId: "table-2", scope: "thisRound"});
    await step("getEventRehearsalMovement", "owner", {sessionId, expectedSetupRevision: room.session.setupRevision, scope: {groupId: "event:whole"}});

    // A colleague opens the practice link on their phone, once it is a new one.
    const {guestUrl} = await step("rotateEventRehearsalGuestLink", "owner", {sessionId});
    const publicRehearsalId = guestUrl.split("/").at(-1);
    const phone = await step("getEventRehearsalGuestBootstrap", "nobody", {publicRehearsalId, clientInstanceId: `${newId("phone")}-0000`, viewerToken: null, slotToken: null});
    await step("submitEventRehearsalGuestAction", "nobody", {publicRehearsalId, slotToken: phone.slotToken, clientActionId: newId("guest"), action: "checkIn"});
    await step("completeEventRehearsal", "owner", {sessionId});
  },
  "a guest types their own answer, the host sorts it, and the guest lets it help choose their group": async (t) => {
    const {step, check} = t;
    const at = {organizerId: ORGANIZER};
    const eventId = await openEvent(t, {startsIn: 600, format: {activityKind: "singlesMixer", interactionModel: "freeFormMixer"}});
    await step("signUpForFreeEvent", "guest", {eventId});
    const {form, definition} = await step("createOrganizerForm", "owner", {...at, templateId: "event-application", requestId: newId("form"), title: "Before the night", defaultTargetKind: "event", defaultTargetId: eventId});
    const {formId, publicFormId} = form;
    const [{questions}] = definition.sections;
    const [name, phone, why] = questions;
    const options = ["Books", "Music"].map((label, index) => ({optionId: `option_story${index}`, label, value: label.toLowerCase()}));
    const taste = {...structuredClone(why), questionId: "question_storytaste", key: "taste", label: "What do you talk about?", kind: "singleChoice", required: false, options, allowsOther: true};
    taste.validation.maxLength = null;
    questions.push(taste);
    const drafted = await step("updateOrganizerFormDraft", "owner", {...at, formId, expectedRevision: form.draftRevision, definition});
    await step("publishOrganizerForm", "owner", {...at, formId, expectedRevision: drafted.form.draftRevision});
    const {activeVersionId: versionId} = (await t.db.doc(`organizerForms/${formId}`).get()).data();
    await step("configureEventAssignmentFeatures", "owner", {eventId, expectedRevision: 0, requestId: newId("rules"), rules: [{featureId: "taste", formId, versionId, questionId: taste.questionId, transformVersion: 1,
      kind: "category", mode: "preferSimilar", weight: 10, optionIds: options.map(({optionId}) => optionId)}]});

    const draft = await step("beginOrganizerFormResponse", "guest", {publicFormId, sourceToken: null, requestId: newId("begin-answers")});
    const on = {draftId: draft.draftId, draftToken: draft.draftToken ?? null};
    const saved = await step("saveOrganizerFormResponseDraft", "guest", {...on, expectedRevision: draft.revision, consentAccepted: true,
      answers: {[name.questionId]: "Sample Guest", [phone.questionId]: PHONES.guest, [why.questionId]: "To meet people", [taste.questionId]: "Board games"}});
    await step("submitOrganizerFormResponse", "guest", {...on, expectedRevision: saved.revision, requestId: newId("submit-answers")});
    const sorting = {surface: "catch_host", idempotencyKey: newId("sort-answers"), input: {eventId, questions: [{featureId: "taste", groups: [{name: "Games", answers: ["Board games"]}]}]}};
    const {previewHash} = await step("sortTypedAnswers", "owner", {...sorting, mode: "preview"});
    const {status} = await step("sortTypedAnswers", "owner", {...sorting, mode: "apply", confirm: {commandId: "groups.sort-answers", previewHash}});
    check(status === "applied", `the typed answer was not sorted: ${status}`);
    const {choices: [choice]} = await step("listEventAssignmentFeatureChoices", "guest", {eventId});
    if (!choice?.canGrant) throw new Error(`The guest's answer is not offered: ${JSON.stringify(choice)}`);
    for (const [expectedRevision, decision] of ["grant", "withdraw"].entries()) {
      await step("setEventAssignmentFeatureConsent", "guest", {eventId, featureId: choice.featureId, responseId: choice.responseId, decision, expectedRevision, requestId: newId("consent")});
    }
  },
};
