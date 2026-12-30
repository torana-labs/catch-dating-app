"use strict";

// An organizer's own assistant, from connecting it to disconnecting it. Every
// call goes through the web address a real assistant uses.

const crypto = require("node:crypto");
const {ORGANIZER, newId, openEvent, typeAnAnswer} = require("./common.cjs");

const at = {organizerId: ORGANIZER};
const REDIRECT = "https://agent.example.com/callback";

/** Connects an assistant as the owner, who ticks [scopes], and returns how to call it. */
async function connect({step, page, lib, lostOne}, scopes) {
  const {BRAND} = lib("platform/generated/brand.js");
  const headers = {"x-forwarded-host": BRAND.web.domain};
  const ask = (method, path, rest) => page("agentDoor", {method, path, ...rest, headers: {...headers, ...rest.headers}});
  const verifier = "v".repeat(48);
  const {body: {client_id: clientId}} = await ask("POST", "/oauth/register", {body: {client_name: "Sample Assistant", redirect_uris: [REDIRECT]}});
  const {location} = await ask("GET", "/oauth/authorize", {query: {client_id: clientId, redirect_uri: REDIRECT, response_type: "code", state: "sample",
    code_challenge_method: "S256", code_challenge: crypto.createHash("sha256").update(verifier).digest("base64url")}});
  const requestId = new URL(location).searchParams.get("connect");
  await step("getAgentConnection", "owner", {requestId});
  const {redirectUrl} = await step("decideAgentConnection", "owner", {requestId, decision: "approve", ...at, scopes});
  const {body: {access_token: token}} = await ask("POST", "/oauth/token", {body: {grant_type: "authorization_code", client_id: clientId, redirect_uri: REDIRECT,
    code: new URL(redirectUrl).searchParams.get("code"), code_verifier: verifier}});
  const send = (method, params) => ask("POST", "/mcp", {headers: {authorization: `Bearer ${token}`}, body: {jsonrpc: "2.0", id: 1, method, params}});
  const used = new Set();
  return {used, send,
    /** Calls one tool, which must do its work, and returns what it answers. */
    use: async (name, input = {}) => {
      let {body} = await send("tools/call", {name, arguments: input});
      // A service of ours went quiet; the assistant is told which, and asks again.
      if (body.result?.isError && lostOne() && JSON.stringify(body.result.content).includes("isn't answering right now")) ({body} = await send("tools/call", {name, arguments: input}));
      if (!body.result || body.result.isError) throw new Error(`${name}: ${JSON.stringify(body.error ?? body.result.content)}\n  sent ${JSON.stringify(input)}`);
      used.add(name);
      return body.result.structuredContent;
    }};
}

module.exports = {
  "an assistant uses every tool a host can give it": async (t) => {
    const {step, check, lib, db, backstage, keepFiles} = t;
    const {AGENT_SCOPES} = lib("platform/generated/agentCommandTools.js");
    const eventId = await openEvent(t, {eventFormat: {version: 1, activityKind: "singlesMixer", interactionModel: "freeFormMixer"},
      eventSuccessDefaults: {enabled: true, selectedModuleIds: [], moduleSelectionConfigured: true}});
    for (const person of ["guest", "stranger"]) await step("signUpForFreeEvent", person, {eventId});
    const {formId, featureId} = await typeAnAnswer(t, eventId);
    // The list hosts and assistants see is kept by a trigger, which doesn't run here.
    await backstage(() => lib("surfaces/host/hostReadModels/simpleStore.js").reconcileSimpleSummary(db, "forms", formId));
    const {send, use, used} = await connect(t, AGENT_SCOPES.map(({id}) => id));

    // It looks around.
    const {events} = await use("events_list", {when: "upcoming"});
    check(events.some((event) => event.eventId === eventId), "the event is missing from the assistant's list");
    await use("events_get", {eventId});
    await use("attendance_get", {eventId});
    const {people: [person]} = await use("people_search", {});
    await use("people_get", {personId: person.personId});
    const {forms} = await use("forms_list");
    check(forms.some((form) => form.formId === formId), "the form is missing from the assistant's list");
    const {responses} = await use("forms_responses", {formId});
    check(responses.length === 1, "the guest's answer is missing");
    await use("money_summary", {eventId});
    await use("billing_get");
    const people = keepFiles("agent-exports");
    const {downloadUrl} = await use("people_export");
    check(downloadUrl && people().length > 0, "there is no file of the host's people");
    // The first call asks for the file, a worker makes it, and the next one links to it.
    const answers = keepFiles("organizer-form-exports");
    const {status: asked} = await use("forms_export", {formId});
    check(asked === "pending", `the form's file isn't being made: ${asked}`);
    const [{id: exportId}] = (await db.collection("organizerFormExports").where("formId", "==", formId).get()).docs;
    await backstage(() => lib("domain/forms/organizerFormExports.js").processOrganizerFormExport(exportId));
    const file = await use("forms_export", {formId});
    check(file.downloadUrl && answers()[0]?.includes("Board games"), `the form's file lacks the answer: ${JSON.stringify(file)}`);

    // It saves drafts, exactly as it previewed them.
    const save = async (tool, input) => {
      const {previewHash} = await use(tool, input);
      const {status, result} = await use("apply_draft", {tool, input, previewHash});
      check(status === "applied", `${tool} was not saved: ${status}`);
      return result;
    };
    await save("event_plan", {name: "Quiet supper", localDate: t.days(20).slice(0, 10), localStartTime: "19:30"});
    await save("promotion_create_kit", {eventId, links: [{label: "Flyer"}]});
    await save("guests_import_list", {eventId, file: {fileName: "friends.csv", contentBase64: Buffer.from("Name,Phone\nSample Friend,+919000000031\n").toString("base64")}});
    const {docs} = await db.collection("eventAttendees").where("eventId", "==", eventId).get();
    check(docs.some((doc) => doc.data().displayName === "Sample Friend"), "the friend is not on the guest list");

    // Anything guests would notice waits for the host.
    const approve = async (tool, input) => {
      const {previewHash} = await use(tool, input);
      const {approvalId} = await use("ask_for_approval", {tool, input, previewHash});
      const {approval} = await step("decideAgentApproval", "owner", {approvalId, decision: "approve", previewHash, surface: "website"});
      check(approval?.status === "approved", `${tool} was not carried out: ${JSON.stringify(approval)}`);
    };
    await use("groups_answers", {eventId});
    await approve("groups_sort_answers", {eventId, questions: [{featureId, groups: [{name: "Games", answers: ["Board games"]}]}]});
    await approve("message_event_update", {eventId, audience: "booked", body: "Doors open at seven."});
    const {approvals} = await use("approvals_status");
    check(approvals.length === 2 && approvals.every(({status}) => status === "approved"), "the assistant isn't told what was approved");
    await use("report_missing_feature", {request: "Print name badges for everyone who booked", fit: "nothing"});

    const {body: {result: {tools}}} = await send("tools/list");
    const missed = tools.map(({name}) => name).filter((name) => !used.has(name));
    check(!missed.length, `no story uses these tools: ${missed.join(", ")}`);
  },
  "an assistant plans a hackathon, and one approval makes it public": async (t) => {
    const {step, check, db} = t;
    const {use} = await connect(t, ["drafts:write"]);
    const plan = {name: "Lantern Build Day", localDate: t.days(20).slice(0, 10), localStartTime: "10:00", durationMinutes: 1440, activity: "openActivity",
      venueName: "Lantern Hall", description: "Build something in a day.", capacity: 60, priceMinor: 0, startFrom: "hackathon"};
    const asked = await use("event_plan", plan);
    check(asked.status === "needs_input", `it didn't ask for the colleges: ${asked.status}`);
    const input = {...plan, questions: [{key: "college", options: ["Northfield", "Eastbrook", "Westlake"]}]};
    const {previewHash} = await use("event_plan", input);
    const {status, result: {eventId}} = await use("apply_draft", {tool: "event_plan", input, previewHash});
    check(status === "applied", `the plan was not saved: ${status}`);
    const saved = (await db.collection("eventSuccessPlans").doc(eventId).get()).data();
    check(saved?.assignmentFeatureRules?.length === 2, "the plan lost its rules");

    // A person picks the exact place on the review page.
    const event = (await db.collection("events").doc(eventId).get()).data();
    await t.put(`events/${eventId}`, {...event, locationDetails: null, startingPointLat: 18.9, startingPointLng: 72.8,
      meetingLocation: {name: event.meetingPoint, address: "1 Harbor Lane", placeId: "place-one", latitude: 18.9, longitude: 72.8, notes: null}});
    const ask = (hash) => use("ask_for_approval", {tool: "event_plan", input: {eventId}, previewHash: hash});
    const shown = await ask(previewHash);
    check(shown.result.missing.length === 0, `it isn't ready to approve: ${shown.result.missing.join(", ")}`);
    const {approvalId} = await ask(shown.previewHash);
    const {approval} = await step("decideAgentApproval", "owner", {approvalId, decision: "approve", previewHash: shown.previewHash, surface: "website"});
    check(approval?.status === "approved", `the plan was not approved: ${JSON.stringify(approval)}`);
    check((await db.collection("events").doc(eventId).get()).data().publicationState === "published", "the event is still private");
    const {docs} = await db.collection("organizerForms").where("defaultTargetId", "==", eventId).get();
    check(docs.length === 1 && docs[0].data().status === "published", "the sign-up form isn't open");
  },
  "a host changes what an assistant may do, then disconnects it": async (t) => {
    const {step, check} = t;
    const {send, use} = await connect(t, ["events:read"]);
    const names = async () => (await send("tools/list")).body.result.tools.map(({name}) => name);
    check(!(await names()).includes("event_plan"), "the assistant can draft events before the host allows it");
    const {organizers: [{agents: [{connectionId}]}]} = await step("listAgentConnections", "owner", at);
    await step("updateAgentConnection", "owner", {...at, connectionId, scopes: ["events:read", "drafts:write"]});
    check((await names()).includes("event_plan"), "the assistant still can't draft events");
    await use("events_list");
    await step("disconnectAgent", "owner", {...at, connectionId});
    const {status} = await send("tools/list");
    check(status === 401, `a disconnected assistant still gets in: ${status}`);
  },
};
