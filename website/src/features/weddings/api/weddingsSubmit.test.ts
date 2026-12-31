import {describe, expect, it} from "vitest";
import {isJoinWaitlistHttpRequest} from "../../../shared/api/joinWaitlistContract";
import {initialStepTwoDraft, type WeddingsApplication} from "../model/weddingsModel";
import {createWeddingsStart, createWeddingsSubmit, weddingsApplicationRequest, weddingsStartRequest} from "./weddingsSubmit";

const application: WeddingsApplication = {
  who: "A wedding planner", what: "A wedding", name: " Meher Shah ", company: "Meher Shah Weddings", phone: "90000 00015", date: "2026-12-12",
  destination: "Udaipur", guests: "150 to 400", tools: ["Spreadsheets"], ...initialStepTwoDraft, lastTime: "",
};

function respond(status: number, body: unknown) {
  return Promise.resolve(new Response(JSON.stringify(body), {status, headers: {"Content-Type": "application/json"}}));
}

describe("weddings submit", () => {
  it("builds a phone-only Host application with the programme answers", () => {
    const request = weddingsApplicationRequest(application);
    expect(request).toMatchObject({fullName: "Meher Shah", phone: "+919000000015", role: "host", programme: "weddings"});
    expect(request.programmeApplication).toMatchObject({planningCompany: "Meher Shah Weddings", weddingDate: "2026-12-12",
      functions: initialStepTwoDraft.functions, teamSize: initialStepTwoDraft.team});
    expect(request.programmeApplication).toMatchObject({applicantRole: "A wedding planner", programmeKind: "A wedding"});
    expect(request.programmeApplication).not.toHaveProperty("freeText");
    expect(weddingsApplicationRequest({...application, company: " "}).programmeApplication).not.toHaveProperty("planningCompany");
    expect("email" in request).toBe(false);
    expect(isJoinWaitlistHttpRequest({...request, analytics: {consent: null, eventId: "weddings_lead_1", formVariant: "host",
      pagePath: "/weddings/apply/", pageTitle: "Catch", submittedAt: "2026-11-08T08:05:00.000Z"}})).toBe(true);
  });

  it("posts to the waitlist route, keeps one request id across retries and surfaces the server's error", async () => {
    const bodies: Array<{analytics: {eventId: string}}> = [];
    let fail = true;
    const submit = createWeddingsSubmit(((_url: string, init: RequestInit) => {
      bodies.push(JSON.parse(String(init.body)));
      if (fail) {
        fail = false;
        return respond(429, {error: "Too many requests. Please try again later."});
      }
      return respond(200, {ok: true, alreadyJoined: false});
    }) as typeof fetch);
    await expect(submit(application)).rejects.toThrow("Too many requests");
    await submit(application);
    expect(bodies).toHaveLength(2);
    expect(bodies[0].analytics.eventId).toBe(bodies[1].analytics.eventId);
  });

  it("saves step 1 marked started, once per set of answers, in a request that outlives the page", async () => {
    const sent: Array<{init: RequestInit; body: {programmeApplication: Record<string, unknown>; analytics: {eventId: string}}}> = [];
    const start = createWeddingsStart(((_url: string, init: RequestInit) => {
      sent.push({init, body: JSON.parse(String(init.body))});
      return respond(200, {ok: true, alreadyJoined: false});
    }) as typeof fetch);
    await start(application, "weddings_lead_a");
    await start(application, "weddings_lead_a");
    expect(sent).toHaveLength(1);
    expect(sent[0].init.keepalive).toBe(true);
    expect(sent[0].body.analytics.eventId).toBe("weddings_lead_a");
    expect(sent[0].body.programmeApplication).toMatchObject({stage: "started", weddingDate: "2026-12-12"});
    expect(sent[0].body.programmeApplication).not.toHaveProperty("functions");
    expect(isJoinWaitlistHttpRequest(sent[0].body)).toBe(true);
    await start({...application, destination: "Jaipur"}, "weddings_lead_a");
    expect(sent).toHaveLength(2);
    expect(weddingsStartRequest(application).phone).toBe("+919000000015");
    expect(weddingsApplicationRequest(application).programmeApplication).not.toHaveProperty("stage");
  });

  it("tries a failed first step again, and never throws", async () => {
    let calls = 0;
    const start = createWeddingsStart((() => {
      calls += 1;
      return calls === 1 ? Promise.reject(new Error("offline")) : respond(400, {error: "no"});
    }) as typeof fetch);
    await start(application, "weddings_lead_a");
    await start(application, "weddings_lead_a");
    expect(calls).toBe(2);
  });

  it("finishes under step 1's id, and takes a new one only when the server refuses it", async () => {
    const ids: string[] = [];
    const statuses = [409, 500, 200];
    const submit = createWeddingsSubmit(((_url: string, init: RequestInit) => {
      ids.push(JSON.parse(String(init.body)).analytics.eventId);
      const status = statuses[ids.length - 1];
      return respond(status, status === 200 ? {ok: true, alreadyJoined: false} : {error: "No"});
    }) as typeof fetch);
    await expect(submit(application, "weddings_lead_a")).rejects.toThrow("No");
    await submit(application, "weddings_lead_a");
    expect(ids[0]).toBe("weddings_lead_a");
    expect(ids[1]).not.toBe("weddings_lead_a");
    expect(ids[2]).toBe(ids[1]);
  });
});
