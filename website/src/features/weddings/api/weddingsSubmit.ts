import {createMarketingEventId, trackMarketingEvent, waitlistAnalyticsPayload} from "../../../shared/analytics/analytics";
import {
  parseJoinWaitlistHttpResponse,
  type JoinWaitlistHTTPRequest,
} from "../../../shared/api/joinWaitlistContract";
import type {WeddingsApplication, WeddingsStart, WeddingsStepOneDraft, WeddingsSubmit} from "../model/weddingsModel";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {activePhoneCountry} from "@content/markets";

const failed = "We couldn't send your application. Please try again.";

type WeddingsRequest = Omit<JoinWaitlistHTTPRequest, "analytics" | "attribution"> & {city: string; role: "host"};

/** Step 1 as a phone-only Host application: a WhatsApp number and no email. */
function stepOneRequest(draft: WeddingsStepOneDraft, more: NonNullable<JoinWaitlistHTTPRequest["programmeApplication"]>): WeddingsRequest {
  const destination = draft.destination.trim();
  return {
    fullName: draft.name.trim(),
    // Step 1 refuses anything that is not a valid mobile number.
    phone: catchPhoneE164(draft.phone, activePhoneCountry) ?? draft.phone.trim(),
    city: destination,
    role: "host",
    website: "",
    programme: "weddings",
    programmeApplication: {
      applicantRole: draft.who,
      programmeKind: draft.what,
      ...(draft.company.trim() ? {planningCompany: draft.company.trim()} : {}),
      city: destination,
      weddingDate: draft.date,
      headcount: draft.guests,
      tools: [...draft.tools],
      ...more,
    },
  };
}

/** Step 1 alone, marked started: staff see who began even if step 2 never comes. */
export function weddingsStartRequest(draft: WeddingsStepOneDraft) {
  return stepOneRequest(draft, {stage: "started"});
}

/** The finished application: both steps, with no stage. */
export function weddingsApplicationRequest(application: WeddingsApplication) {
  const lastTime = application.lastTime.trim();
  return stepOneRequest(application, {
    functions: application.functions,
    hotels: application.hotels,
    teamSize: application.team,
    flyingInShare: application.flying,
    wants: [...application.wants],
    ...(lastTime ? {freeText: lastTime} : {}),
    source: application.heard,
  });
}

function send(post: typeof fetch, packet: WeddingsRequest, applicationId: string, keepalive = false) {
  const body: JoinWaitlistHTTPRequest = {...packet, ...waitlistAnalyticsPayload(applicationId, "host")};
  return post("/api/join-waitlist", {
    method: "POST",
    headers: {"Content-Type": "application/json"},
    body: JSON.stringify(body),
    // Step 1 goes out as the page changes, so it must outlive the page.
    ...(keepalive ? {keepalive} : {}),
  });
}

/** Continue on step 1: posts it once per set of answers, under the id the finished application will use. */
export function createWeddingsStart(post: typeof fetch = (...args) => fetch(...args)): WeddingsStart {
  let sent = "";
  return async (draft, applicationId) => {
    const packet = weddingsStartRequest(draft);
    const signature = applicationId + JSON.stringify(packet);
    if (sent === signature) return;
    sent = signature;
    const response = await send(post, packet, applicationId, true).catch(() => null);
    if (!response?.ok && sent === signature) sent = "";
  };
}

export const startWeddingsApplication = createWeddingsStart();

/**
 * The intake front door for /weddings/apply/: posts to the site's waitlist
 * route under the id step 1 was saved with, so the server completes that
 * record. A retry reuses the id. If an earlier try did arrive and the answers
 * have changed since, the server refuses the id (409) and they go as a new one.
 */
export function createWeddingsSubmit(post: typeof fetch = (...args) => fetch(...args)): WeddingsSubmit {
  /** The id this application goes under, when it is not the one step 1 used. */
  let own: string | null = null;
  let refused: string | null = null;
  return async (application, applicationId) => {
    const packet = weddingsApplicationRequest(application);
    let id = applicationId && applicationId !== refused ? applicationId : own ??= createMarketingEventId("weddings_lead");
    let response = await send(post, packet, id);
    if (response.status === 409) {
      refused = id;
      id = own = createMarketingEventId("weddings_lead");
      response = await send(post, packet, id);
    }
    const data = parseJoinWaitlistHttpResponse(await response.json().catch(() => ({})));
    if (!response.ok || !("ok" in data)) throw new Error("error" in data ? data.error : failed);
    trackMarketingEvent("generate_lead", {city: packet.city, event_id: id, form_variant: "host", lead_type: "weddings"});
    own = null;
  };
}

export const submitWeddingsApplication = createWeddingsSubmit();
