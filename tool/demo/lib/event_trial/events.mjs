// The two example events, from one message to the last photo. Every step goes
// through the calls the apps, the website and a real assistant make. Only
// three things are written directly, and each says so: the exact place, which
// a host picks on a map; the start time, so that an event booked for another
// day can be run now; and the mark that says the data is made up.
import {createHash} from "node:crypto";
import {createFunctionsRequire} from "../../../lib/repo_paths.mjs";
import {assistantName, markOf} from "./people.mjs";
import {TrialError, each, newId, sleep} from "./world.mjs";

const REDIRECT = "https://agent.example.com/callback";
const MINUTE = 60_000;
const PLACE = {address: "1 Harbor Lane", placeId: "trial-place", latitude: 19.07, longitude: 72.87, notes: null};
const RUNTIME_TERMS = "event-runtime-v1";

export function check(ok, message) {
  if (!ok) throw new TrialError(message);
}

/** The next Saturday at least two days away, as YYYY-MM-DD in India. */
export function nextSaturday(now = new Date()) {
  const day = new Date(now.getTime() + 5.5 * 60 * MINUTE + 2 * 24 * 60 * MINUTE);
  day.setUTCDate(day.getUTCDate() + (6 - day.getUTCDay() + 7) % 7);
  return day.toISOString().slice(0, 10);
}

const TOURNAMENT = {
  title: "Pickleball tournament",
  prompt: "Host a doubles pickleball tournament on Saturday, 9 to 1, 32 players, 4 courts, ₹800 each. Pools, then knockout.",
  guests: 32,
  plan: (localDate) => ({name: "Trial Pickleball Doubles", localDate, localStartTime: "09:00", durationMinutes: 240, activity: "pickleball",
    venueName: "Trial Courts", description: "A made-up tournament for a trial.", capacity: 32, priceMinor: 80000, cancellationPolicy: "standard",
    startFrom: "tournament", courts: 4}),
};
const HACKATHON = {
  title: "Hackathon",
  prompt: "Host a 24-hour hackathon for 60 students, teams of 4. People can bring a team. Mix colleges, and put a designer on every team. Five minutes each on stage at the end.",
  guests: 60,
  plan: (localDate) => ({name: "Trial Build Day", localDate, localStartTime: "10:00", durationMinutes: 1440, activity: "openActivity",
    venueName: "Trial Hall", description: "A made-up hackathon for a trial.", capacity: 60, priceMinor: 0, startFrom: "hackathon"}),
};
const COLLEGES = ["Northfield", "Eastbrook", "Westlake"];
export const EXAMPLES = {tournament: TOURNAMENT, hackathon: HACKATHON};

/** The host's organizer, marked as made up before anything else uses it. */
export async function openOrganizer(t) {
  const {organizerId} = await t.call("createOrganizer", t.cast.host, {name: `Trial Organizer ${t.runId.slice(-4)}`, description: "A made-up organizer for a trial run.",
    location: "in-mh-mumbai", area: "Trial Quarter"});
  await t.db.doc(`organizers/${organizerId}`).update(markOf(t.runId));
  await t.call("updateOrganizer", t.cast.host, {organizerId, fields: {publicListingEnabled: true}});
  return organizerId;
}

/** Connects an assistant for the host, as a chat app would. */
export async function connectAssistant({call, page, cast, retried, runId}, organizerId) {
  const door = (method, path, rest) => page("agentDoor", method, path, rest);
  const verifier = newId("verifier").padEnd(48, "v");
  const registered = await door("POST", "/oauth/register", {body: {client_name: assistantName(runId), redirect_uris: [REDIRECT]}});
  check(registered.body?.client_id, `the assistant couldn't register: HTTP ${registered.status}`);
  const clientId = registered.body.client_id;
  const {location, status} = await door("GET", "/oauth/authorize", {query: {client_id: clientId, redirect_uri: REDIRECT, response_type: "code", state: "trial",
    code_challenge_method: "S256", code_challenge: createHash("sha256").update(verifier).digest("base64url")}});
  const requestId = location && new URL(location).searchParams.get("connect");
  check(requestId, `the assistant wasn't sent to the approval page: HTTP ${status}`);
  await call("getAgentConnection", cast.host, {requestId});
  const {redirectUrl} = await call("decideAgentConnection", cast.host, {requestId, decision: "approve", organizerId, scopes: ["drafts:write"]});
  const {body} = await door("POST", "/oauth/token", {body: {grant_type: "authorization_code", client_id: clientId, redirect_uri: REDIRECT,
    code: new URL(redirectUrl).searchParams.get("code"), code_verifier: verifier}});
  check(body?.access_token, "the assistant got no access");
  return async (name, input) => {
    const send = () => door("POST", "/mcp", {headers: {authorization: `Bearer ${body.access_token}`},
      body: {jsonrpc: "2.0", id: 1, method: "tools/call", params: {name, arguments: input}}});
    let answer = await send();
    for (let again = 0; again < 3 && JSON.stringify(answer.body?.result?.content ?? "").includes("Try again."); again++) {
      retried.push(name);
      await sleep(2000);
      answer = await send();
    }
    const result = answer.body?.result;
    check(result && !result.isError, `${name}: ${JSON.stringify(answer.body?.error ?? result?.content ?? answer.status)}`);
    return result.structuredContent;
  };
}

/** Saves a plan exactly as the assistant previewed it. */
async function savePlan(ask, input) {
  const preview = await ask("event_plan", input);
  check(preview.previewHash, `the plan wasn't accepted: ${JSON.stringify(preview.result?.problems ?? preview)}`);
  const saved = await ask("apply_draft", {tool: "event_plan", input, previewHash: preview.previewHash});
  check(saved.status === "applied", `the plan wasn't saved: ${saved.status}`);
  return {eventId: saved.result.eventId, plan: preview.result.plan};
}

const review = (t, input) => t.call("approveEventPlan", t.cast.host, {mode: "preview", idempotencyKey: newId("approve"), surface: "website", input});

/** The host's one approval, on the page the assistant links to. */
async function approve(t, ask, {organizerId, eventId}) {
  const event = (await t.db.doc(`events/${eventId}`).get()).data();
  const {latitude, longitude} = PLACE;
  await t.db.doc(`events/${eventId}`).update({meetingLocation: {...PLACE, name: event.meetingPoint}, locationDetails: null,
    startingPointLat: latitude, startingPointLng: longitude, synthetic: true});
  const {result, previewHash} = await review(t, {organizerId, eventId});
  check(result.missing.length === 0, `it isn't ready to approve; still missing: ${result.missing.join(", ")}`);
  const asked = await ask("ask_for_approval", {tool: "event_plan", input: {eventId}, previewHash});
  check(asked.approvalId, `the assistant couldn't ask for approval: ${JSON.stringify(asked)}`);
  const {approval} = await t.call("decideAgentApproval", t.cast.host, {approvalId: asked.approvalId, decision: "approve", previewHash, surface: "website"});
  check(approval?.status === "approved", `the approval ended as ${approval?.status}`);
  check((await t.db.doc(`events/${eventId}`).get()).data().publicationState === "published", "the event is still private");
  return result;
}

/** Moves the event so that it began five minutes ago. */
async function startNow({db, admin}, eventId) {
  const event = (await db.doc(`events/${eventId}`).get()).data();
  const start = Math.floor(Date.now() / MINUTE - 5) * MINUTE;
  const length = event.endTime.toMillis() - event.startTime.toMillis();
  const at = (millis) => admin.firestore.Timestamp.fromMillis(millis);
  await db.doc(`events/${eventId}`).update({startTime: at(start), endTime: at(start + length)});
}

const listed = async ({db}, eventId) => (await db.collection("eventAttendees").where("eventId", "==", eventId).get()).docs;

/** The first [count] on the guest list are ticked off at the door. */
async function checkIn(t, eventId) {
  const places = await listed(t, eventId);
  await each(places, (doc) => t.call("setEventAttendeeAttendance", t.cast.host, {eventId, attendeeId: doc.id, desiredCheckedIn: true,
    expectedRevision: doc.data().attendanceRevision ?? 0, clientOperationId: newId("trial-check-in")}), t.atOnce);
  const arrived = (await listed(t, eventId)).filter((doc) => doc.data().status === "checkedIn").length;
  check(arrived === places.length, `${arrived} of ${places.length} are checked in`);
  return arrived;
}

const boardOf = async ({db}, eventId) => (await db.doc(`eventContests/${eventId}`).get()).data();

/** Who is in each pair or team, as account ids. */
async function teamsOf(t, eventId) {
  const uidOf = new Map((await listed(t, eventId)).map((doc) => [doc.id, doc.data().linkedUid]));
  const {docs} = await t.db.collection("eventEntries").where("eventId", "==", eventId).get();
  return new Map(docs.filter((doc) => doc.data().status !== "withdrawn").map((doc) => [doc.id, doc.data().attendeeIds.map((id) => uidOf.get(id))]));
}

/** Two friends come together: one starts a pair or team, the others join from its link. */
async function comeTogether(t, eventId, [first, ...rest], name) {
  const {mine} = await t.call("manageEventEntry", first, {eventId, action: "start", name});
  for (const friend of rest) await t.call("manageEventEntry", friend, {eventId, action: "join", entryId: mine.entryId});
  return [first, ...rest].map(({uid}) => uid);
}

const together = (teams, uids) => [...teams.values()].some((members) => uids.every((uid) => members.includes(uid)));

async function drawAndShow(t, eventId) {
  const {ruleResults = []} = await t.call("generateEventSuccessPods", t.cast.host, {eventId});
  await t.call("manageEventContests", t.cast.host, {eventId, action: "draw"});
  await t.call("manageEventContests", t.cast.host, {eventId, action: "show"});
  const {token} = await t.call("manageEventScreenLink", t.cast.host, {eventId, action: "turnOn"});
  const {board} = await t.call("getEventScreen", t.cast.host, {eventId, token});
  check(board.contests.length > 0, "the big screen shows nothing");
  return ruleResults.map(({summary}) => summary);
}

/** Plays every match: the host sends it on, and both sides enter the score. */
async function playMatches(t, eventId, teams) {
  const byUid = new Map(t.cast.guests.map((guest) => [guest.uid, guest]));
  let played = 0;
  for (;;) {
    const {contests} = await boardOf(t, eventId);
    const busy = new Set();
    const ready = contests.filter((contest) => {
      const sides = contest.sides.map(({entryId}) => entryId);
      if (contest.status !== "scheduled" || busy.has(contest.resourceUnitId) || sides.some((id) => busy.has(id))) return false;
      [contest.resourceUnitId, ...sides].forEach((id) => busy.add(id));
      return true;
    });
    if (!ready.length) {
      const open = contests.filter(({status}) => !["final", "walkover", "cancelled"].includes(status));
      check(!open.length, `${open.length} matches never finished: ${open.map(({id, status}) => `${id} ${status}`).join(", ")}`);
      return played;
    }
    for (const contest of ready) {
      const on = {eventId, contestId: contest.id, sideEntryIds: contest.sides.map(({entryId}) => entryId)};
      await t.call("manageEventContests", t.cast.host, {...on, action: "call"});
      const scores = played % 3 === 0 ? [7, 11] : [11, 6];
      for (const side of on.sideEntryIds) await t.call("reportEventContestResult", byUid.get(teams.get(side).find(Boolean)), {...on, scores});
      played++;
    }
  }
}

/** Guests who came add photos, and another guest sees what the host lets through. */
async function sharePhotos(t, eventId, guests) {
  const sharp = createFunctionsRequire()("sharp");
  const [viewer, ...takers] = guests;
  const statuses = await each(takers, async (guest, index) => {
    const photoId = newId("trialphoto");
    const bytes = await sharp({create: {width: 640, height: 480, channels: 3, background: ["#cc6633", "#3366cc", "#66aa55"][index % 3]}}).jpeg().toBuffer();
    await t.upload(guest, `events/${eventId}/guestPhotoUploads/${guest.uid}/${photoId}/original.jpg`, bytes);
    const {photo} = await t.call("addEventHostPhoto", guest, {eventId, photoId});
    if (photo.status === "held") await t.call("showEventHostPhoto", t.cast.host, {eventId, photoId});
    return photo.status;
  }, t.atOnce);
  const {photos} = await t.call("listEventHostPhotos", viewer, {eventId, includeHeld: true});
  const shown = photos.filter(({status}) => status === "shown").length;
  check(shown === takers.length, `${shown} of ${takers.length} photos can be seen by another guest`);
  // The local emulators can't make a link that opens.
  if (!t.emulator) {
    const picture = await fetch(photos[0].displayUrl);
    check(picture.ok && picture.headers.get("content-type") === "image/jpeg", `a photo's link doesn't open: HTTP ${picture.status}`);
  }
  const held = statuses.filter((status) => status === "held").length;
  return `${shown} photos${held ? `; the automatic check left ${held} for the host to let through` : ""}`;
}

export async function runTournament(t, {organizerId, ask, step}) {
  const guests = t.cast.guests.slice(0, TOURNAMENT.guests);
  const {eventId, plan} = await step("The assistant turns the message into a plan", async () => {
    const saved = await savePlan(ask, TOURNAMENT.plan(nextSaturday()));
    check(saved.plan.schedule.entryCount === 16 && saved.plan.courts === 4, `it planned ${JSON.stringify(saved.plan.schedule)}`);
    return saved;
  }, ({eventId, plan: {schedule, courts}}) => `${schedule.entryCount} pairs, ${schedule.contestCount} matches, ${courts} courts (event ${eventId})`);
  void plan;
  await step("₹800 a place is refused until the organizer can be paid", async () => {
    const {result} = await review(t, {organizerId, eventId});
    check(result.missing.includes("payments"), `payments should be missing; got ${result.missing.join(", ") || "nothing"}`);
  });
  await step("The price becomes 0, so that no money moves", () => savePlan(ask, {eventId, priceMinor: 0}));
  await step("One approval makes it public", () => approve(t, ask, {organizerId, eventId}));
  await step("32 guests sign up", async () => {
    await each(guests, (guest) => t.call("signUpForFreeEvent", guest, {eventId}), t.atOnce);
    const count = (await listed(t, eventId)).length;
    check(count === guests.length, `${count} are on the guest list`);
  });
  const pair = await step("Two friends sign up as a pair", () => comeTogether(t, eventId, guests.slice(0, 2), "Trial Aces"));
  await step("The event starts, and everyone is checked in", async () => {
    await startNow(t, eventId);
    return checkIn(t, eventId);
  }, (count) => `${count} guests`);
  const teams = await step("Pairs and matches are drawn and shown", async () => {
    await drawAndShow(t, eventId);
    const made = await teamsOf(t, eventId);
    check(made.size === 16 && [...made.values()].every((members) => members.length === 2), `it made ${made.size} pairs`);
    check(together(made, pair), "the two friends were split up");
    return made;
  }, (made) => `${made.size} pairs, and the friends are together`);
  await step("Every match is played, and both sides enter the score", () => playMatches(t, eventId, teams), (count) => `${count} matches`);
  await step("There is a winner", async () => {
    const {placings, entries} = await boardOf(t, eventId);
    const first = placings.find(({place}) => place === 1);
    check(first, "nobody came first");
    return entries.find(({entryId}) => entryId === first.entryId)?.name;
  }, (name) => name);
  await step("Guests share photos", () => sharePhotos(t, eventId, guests.slice(0, 4)), (text) => text);
}

/** A guest opens the sign-up form, answers it and sends it. */
async function apply(t, eventId, publicFormId, guest, answersByKey) {
  const draft = await t.call("beginOrganizerFormResponse", guest, {publicFormId, sourceToken: null, requestId: newId("begin")});
  const {definition} = await t.call("getPublicOrganizerForm", guest, {publicFormId, sourceToken: null}).then((form) => form.form ?? form);
  const questions = definition.sections.flatMap((section) => section.questions);
  const answers = Object.fromEntries(questions.flatMap((question) => {
    const value = question.key in answersByKey ? answersByKey[question.key] : question.kind === "phone" ? guest.phone : guest.name;
    const option = question.options?.find(({label}) => label === value);
    return [[question.questionId, option?.value ?? value]];
  }));
  const on = {draftId: draft.draftId, draftToken: draft.draftToken ?? null};
  // The page says which answers make the groups; sending it on is the guest's yes.
  const grouping = questions.some(({usedForGrouping}) => usedForGrouping) ? {groupingChoices: {optedOut: false, allowedQuestionIds: []}} : {};
  const saved = await t.call("saveOrganizerFormResponseDraft", guest, {...on, expectedRevision: draft.revision, consentAccepted: true, answers, ...grouping});
  return (await t.call("submitOrganizerFormResponse", guest, {...on, expectedRevision: saved.revision, requestId: newId("submit")})).responseId;
}

/**
 * Asks [read] until it has an answer; background work fills these in. The
 * emulators do that work one piece at a time, so there it can take minutes.
 */
async function eventually(t, what, read) {
  for (let attempt = 0; attempt < (t.emulator ? 900 : 60); attempt++) {
    const value = await read();
    if (value !== undefined) return value;
    await sleep(1000);
  }
  throw new TrialError(`${what} never appeared`);
}

/** Before offering places, the host confirms that this event is free. */
async function confirmFree(t, {organizerId, eventId}) {
  const reviewedDefaultsHash = await eventually(t, "The organizer's usual settings", async () =>
    (await t.db.doc(`hostEventSetupDefaultViews/${organizerId}`).get()).data()?.view?.preferencesHash);
  const {setupRevision} = (await t.db.doc(`events/${eventId}`).get()).data();
  const usual = Object.fromEntries(["usualDurationMinutes", "preferredVenueId", "offerMessageTemplate", "paymentInstructions", "paymentLink",
    "admissionPreset"].map((name) => [name, {mode: "inherit"}]));
  await t.call("configureEventOfferPreferences", t.cast.host, {organizerId, eventId, requestId: newId("terms"), expectedPreferencesRevision: 0,
    expectedEventSourceRevision: setupRevision, reviewedDefaultsHash, intents: {...usual, collectionPreference: {mode: "clear"}, currency: {mode: "set", value: "INR"},
      offerValidityMinutes: {mode: "set", value: 1440}, expectedAmountMinor: {mode: "set", value: 0}}});
}

/** Each person is answered on their own; the host presses again for any that failed. */
async function letIn(t, organizerId, applications) {
  let left = applications;
  for (let press = 0; press < 8 && left.length; press++) {
    if (press) t.retried.push("answerOrganizerApplications");
    const {applications: answered} = await t.call("answerOrganizerApplications", t.cast.host, {organizerId, applications: left});
    const stuck = answered.filter(({outcome}) => !["sent", "answered", "failed"].includes(outcome));
    check(!stuck.length, `${stuck.length} people couldn't be let in: ${stuck[0]?.outcome}`);
    const failed = new Set(answered.filter(({outcome}) => outcome === "failed").map(({applicationId}) => applicationId));
    left = left.filter(({applicationId}) => failed.has(applicationId));
  }
  check(!left.length, `${left.length} people still couldn't be let in after 8 tries`);
}

/** The host lets each applicant in, offers a free place, and adds them. */
async function admit(t, {organizerId, eventId, responses}) {
  const {host} = t.cast;
  const applicants = [];
  for (const responseId of responses) {
    applicants.push({responseId, applicationId: await eventually(t, "An application", async () =>
      (await t.db.collection("organizerApplications").where("latestResponseId", "==", responseId).limit(1).get()).docs[0]?.id)});
  }
  for (let from = 0; from < applicants.length; from += 25) {
    const batch = applicants.slice(from, from + 25);
    const applications = batch.map(({applicationId}) => ({applicationId, pile: "letIn"}));
    await t.call("sortOrganizerApplications", host, {organizerId, applications});
    await letIn(t, organizerId, applications);
    // Letting someone in finds them in People, or adds them.
    const people = await t.db.getAll(...batch.map(({applicationId}) => t.db.doc(`organizerApplications/${applicationId}`)));
    batch.forEach((applicant, index) => {
      applicant.contactId = people[index].data().contactId;
    });
    const offers = {organizerId, eventId, mode: "offer", rows: batch.map(({contactId, applicationId}) => ({organizerId, eventId, contactId, applicationId,
      sourceKind: "application", expiresAtMillis: Date.now() + 24 * 60 * MINUTE, organizerPaymentLink: null}))};
    const {planDigest} = await t.call("previewEventOffers", host, offers);
    const {results} = await t.call("commitEventOffers", host, {...offers, planDigest, requestId: newId("offers")});
    for (const [index, {offerId}] of results.entries()) {
      const {contactId, responseId} = batch[index];
      const guest = {organizerId, eventId, contactId, responseId, offerId};
      const seen = await t.call("previewOrganizerFormAdmission", host, guest);
      check(seen.canCommit, `one of them can't be added: ${seen.blocker?.message}`);
      await t.call("commitOrganizerFormAdmission", host, {...guest, expectedOfferRevision: seen.expectedOfferRevision,
        expectedOfferGeneration: seen.expectedOfferGeneration, expectedLedgerRevision: seen.expectedLedgerRevision, requestId: newId("admit")});
    }
  }
}

export async function runHackathon(t, {organizerId, ask, step}) {
  const guests = t.cast.guests.slice(0, HACKATHON.guests);
  const input = {...HACKATHON.plan(nextSaturday()), questions: [{key: "college", options: COLLEGES}]};
  await step("The assistant is asked which colleges to offer", async () => {
    const {status} = await ask("event_plan", HACKATHON.plan(nextSaturday()));
    check(status === "needs_input", `it answered ${status}`);
  });
  const {eventId} = await step("The assistant turns the message into a plan", () => savePlan(ask, input), (saved) => `event ${saved.eventId}`);
  await step("One approval makes it public and opens the sign-up form", () => approve(t, ask, {organizerId, eventId}));
  const collegeOf = new Map(guests.map(({uid}, index) => [uid, COLLEGES[index % COLLEGES.length]]));
  // 15 teams of 4 need 15 designers, and there are exactly 15.
  const roleOf = new Map(guests.map(({uid}, index) => [uid, index % 4 === 0 ? "Designer" : index % 4 === 3 ? "Product and pitch" : "Developer"]));
  const responses = await step("60 students answer the form", async () => {
    const {docs: [form]} = await t.db.collection("organizerForms").where("defaultTargetId", "==", eventId).get();
    check(form?.data().status === "published", "the sign-up form isn't open");
    return each(guests, (guest) => apply(t, eventId, form.data().publicFormId, guest,
      {college: collegeOf.get(guest.uid), major: "Engineering", role: roleOf.get(guest.uid)}), t.atOnce);
  });
  await step("The host confirms the event is free", () => confirmFree(t, {organizerId, eventId}));
  await step("The host lets them in", async () => {
    await admit(t, {organizerId, eventId, responses});
    const places = await listed(t, eventId);
    check(places.length === guests.length, `${places.length} are on the guest list`);
    return places.filter((doc) => !doc.data().linkedUid).length;
  }, (unlinked) => `60 places${unlinked ? `; ${unlinked} aren't linked to the guest's account until they open their event page, and can't be put in a team before that` : ""}`);
  await step("Every guest opens their event page", async () => {
    const {runtimeAccess} = (await t.db.doc(`events/${eventId}`).get()).data();
    await each(guests, (guest) => t.call("claimEventRuntimeAccess", guest, {publicRuntimeId: runtimeAccess.publicRuntimeId, displayName: guest.name,
      runtimeTermsVersion: RUNTIME_TERMS}), t.atOnce);
    const places = await listed(t, eventId);
    const unlinked = places.filter((doc) => !doc.data().linkedUid).length;
    check(places.length === guests.length && !unlinked, `${places.length} places, ${unlinked} still not linked to an account`);
  });
  const friends = await step("Three friends bring a team", () => comeTogether(t, eventId, guests.slice(0, 3), "Trial Lanterns"));
  await step("The event starts, and everyone is checked in", async () => {
    await startNow(t, eventId);
    return checkIn(t, eventId);
  }, (count) => `${count} guests`);
  let said = [];
  const teams = await step("Teams and stage turns are made and shown", async () => {
    said = await drawAndShow(t, eventId);
    const made = await teamsOf(t, eventId);
    check(made.size === 15 && [...made.values()].every((members) => members.length === 4), `it made teams of ${[...made.values()].map((members) => members.length).join(", ")}`);
    check(together(made, friends), "the friends were split up");
    return made;
  }, (made) => `${made.size} teams of 4, and the friends are together`);
  await step("Every team has a designer and mixed colleges", async () => {
    const all = [...teams.values()];
    const without = all.filter((members) => !members.some((uid) => roleOf.get(uid) === "Designer")).length;
    check(!without, `${without} teams have no designer`);
    const oneCollege = all.filter((members) => new Set(members.map((uid) => collegeOf.get(uid))).size === 1).length;
    check(!oneCollege, `${oneCollege} teams are all from one college`);
    // Teams can look right by luck, so the host has to be told both rules ran.
    check(said.length === 2, `the host was told about ${said.length} rules, not 2`);
    check(!said.some((text) => /answer/iu.test(text)), `answers were missing: ${said.join(" ")}`);
    return said.join(" ");
  }, (text) => text);
  await step("Every team takes the stage, and two judges mark it", async () => {
    await each(t.cast.judges, (judge) => t.call("grantEventStaff", t.cast.host,
      {eventId, phoneNumber: judge.phone, expiresAtMillis: Date.now() + 180 * MINUTE, role: "judge"}), 1);
    const {contests} = await boardOf(t, eventId);
    for (const [index, {id: contestId, sides: [{entryId}]}] of contests.entries()) {
      const on = {eventId, contestId, sideEntryIds: [entryId]};
      await t.call("manageEventContests", t.cast.host, {...on, action: "call"});
      await each(t.cast.judges, (judge, seat) => t.call("saveEventContestMark", judge, {eventId, entryId, mark: 4 + (index * 5 + seat) % 7}), t.atOnce);
      if (index === contests.length - 1) await t.call("manageEventContests", t.cast.host, {...on, action: "finish"});
    }
    return contests.length;
  }, (count) => `${count} turns`);
  await step("The host reveals the results", async () => {
    await t.call("manageEventContests", t.cast.host, {eventId, action: "reveal"});
    const {placings, entries} = await boardOf(t, eventId);
    const first = placings.find(({place}) => place === 1);
    check(first && placings.length === 15, `${placings.length} teams were placed`);
    return entries.find(({entryId}) => entryId === first.entryId)?.name;
  }, (name) => `${name} came first`);
  await step("Guests share photos", () => sharePhotos(t, eventId, guests.slice(0, 4)), (text) => text);
}
