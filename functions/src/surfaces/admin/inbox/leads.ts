/* eslint-disable max-len */
import {BRAND} from "../../../platform/generated/brand";
import {leadFirstName} from "../../../domain/messaging/catchMessaging/catchTemplates";
import {WALKTHROUGH_COLLECTIONS} from "../../../domain/sales/walkthroughs/model";
import type {InboxItemDocument} from "./model";

type Data = Record<string, unknown>;

const record = (value: unknown): Data => value && typeof value === "object" && !Array.isArray(value) ? value as Data : {};
const text = (value: unknown): string | null => typeof value === "string" && value.trim() ? value.trim() : null;

/**
 * Whether a website enquiry is about hosting, so Sales works it. A person
 * asking for plans in their city, or for the guest app, is not.
 */
export function isHostLead(intent: Data): boolean {
  if (intent.leadKind === "city_alerts") return false;
  if (intent.leadKind === "app_link") return record(record(intent.lead).appLink).app === "host";
  return true;
}

/** What they asked for and one question back, by the kind of form they sent. */
function opening(source: Data): string {
  const lead = record(source.lead);
  switch (source.leadKind) {
  case "guide": {
    const format = text(record(lead.guide).format)?.replace(/[_-]+/gu, " ").toLowerCase();
    return `You asked for our ${format ? `${format} ` : ""}guide, and I can send it here. What do you run at the moment, and in which city?`;
  }
  case "walkthrough": return "You asked for a walkthrough. Which day and time suit you for a 15-minute call?";
  case "demo": return "You asked for a demo. Which day and time suit you for a 15-minute call? Tell me what you host and I'll show you that.";
  case "venue": {
    const space = text(record(lead.venue).spaceName);
    return `Thank you for offering ${space ?? "your space"} for events. Which nights is it free, and how many people does it hold?`;
  }
  case "story": return "Thank you for putting your community forward for a story. When could we talk for 15 minutes?";
  case "referral": {
    const host = text(record(lead.referral).hostName);
    return `Thank you for telling us about ${host ?? "a host"}. Could you introduce us here?`;
  }
  case "org_contact": return "Thank you for writing to us. What would you like to run, and when?";
  case "app_link": return `You asked for the ${BRAND.stores.hostAppName} app link. Did it reach you, and what do you host?`;
  default: return `Thank you for asking about running events on ${BRAND.name}. What do you host, and in which city?`;
  }
}

/** A ready WhatsApp message: staff read it, change it and send it themselves. Nothing here sends. */
export function leadReplyDraft(item: Pick<InboxItemDocument, "sourceKind">, source: Data, staffName: string | null): string {
  const walkthrough = item.sourceKind === "walkthroughBooking";
  const first = leadFirstName(walkthrough ? source.name : source.fullName);
  const slot = text(record(source.slot).label);
  const body = walkthrough ? `You booked a walkthrough${slot ? ` for ${slot}` : ""}. Does that time still suit you?` : opening(source);
  return `Hi${first === "there" ? "" : ` ${first}`}, this is ${staffName ? `${leadFirstName(staffName)} from ${BRAND.name}` : BRAND.name}. ${body}`;
}

/** The number to reply to, when they gave a whole one. */
export function leadPhone(source: Data): string | null {
  const phone = text(source.phone);
  return phone && /^\+[1-9]\d{6,14}$/u.test(phone) ? phone : null;
}

/** The document a lead came from. */
export async function readLeadSource(db: FirebaseFirestore.Firestore, item: InboxItemDocument): Promise<Data> {
  const collection = item.sourceKind === "walkthroughBooking" ? WALKTHROUGH_COLLECTIONS.bookings : "salesInboundIntents";
  return (await db.collection(collection).doc(item.sourceId).get()).data() ?? {};
}
