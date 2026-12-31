import {createHash} from "node:crypto";
import {BRAND} from "../../platform/generated/brand";
import type {LaunchWaitlistDocument, UserProfileDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {marketForIdOrAlias} from "../../platform/locations/marketConfig";
import {validMobileNumber} from "../../platform/contact/mobileNumber";
import {
  catchWithdrewAllWhatsapp,
  contactPermissionRef,
  readContactPermission,
} from "../../platform/contact/contactPermissions";
import {CATCH_TEMPLATES} from "./catchMessaging/catchTemplates";
import type {MessageTypeDefinition, RenderedMessage} from
  "./transactional/registry";

export const LAUNCH_WAITLIST = "launchWaitlist";

/** A launch notice as the website stored it (sales/waitlist/joinWaitlist). */
export type LaunchNotice = LaunchWaitlistDocument & {
  notice?: unknown;
  cityId?: unknown;
  opening?: {subject?: unknown};
};

/**
 * One person and one city, however often or however they spelt it when they
 * asked. It names the message, so each person gets one per city, and keeps
 * their number out of the outbox.
 */
export function cityOpeningSubject(cityId: string, phoneE164: string): string {
  return "co_" + createHash("sha256")
    .update(JSON.stringify([cityId, phoneE164])).digest("hex");
}

/** Whether someone asked, on WhatsApp, to hear when we open in a city. */
export function askedAboutOpening(notice: LaunchNotice): boolean {
  const consent = (notice.consents as Record<string, {granted?: unknown;
    channel?: unknown}> | undefined)?.launchNotice;
  return notice.channel === "whatsapp" && notice.notice !== "appLaunch" &&
    consent?.granted === true && consent.channel === "whatsapp";
}

/** What we say when a city opens, or null while it isn't open. */
export function renderCityOpening(cityId: unknown):
  NonNullable<RenderedMessage["whatsapp"]> & {text: string} | null {
  const market = typeof cityId === "string" ? marketForIdOrAlias(cityId) :
    null;
  if (market?.lifecycle !== "live") return null;
  const variables = {city: market.label,
    city_link: `${BRAND.web.origin}/?city=${market.slug}`};
  return {template: "city_open", variables,
    text: CATCH_TEMPLATES.city_open.text(variables)};
}

/**
 * "We're open in your city", once, to someone who asked for it. The subject
 * names a launch notice staff approved for sending
 * (sales/notifySignups/cityOpening.ts); the notice itself is the person's yes.
 */
export const cityOpeningMessage: MessageTypeDefinition = {
  type: "cityOpening",
  lanes: ["whatsapp"],
  resolve: async ({db, tx, context}) => {
    const stop = (reason: string) => ({kind: "stop" as const, reason});
    const found = await tx.get(db.collection(LAUNCH_WAITLIST)
      .where("opening.subject", "==", context.subjectId).limit(1));
    const notice = found.docs[0]?.data() as LaunchNotice | undefined;
    if (!notice || !askedAboutOpening(notice)) return stop("noRequest");
    const phoneE164 = validMobileNumber(notice.phone);
    const whatsapp = renderCityOpening(notice.cityId);
    if (!whatsapp) return stop("cityNotOpen");
    if (!phoneE164) return stop("noPhone");

    // They may have an account by now, and have turned our WhatsApp off there.
    const users = await tx.get(db.collection("users")
      .where("phoneNumber", "==", phoneE164).limit(2));
    const sender = {kind: "catch" as const};
    for (const user of users.docs) {
      const {deleted} = user.data() as UserProfileDocument &
        {deleted?: boolean};
      const permission = deleted ? null : readContactPermission(
        (await tx.get(contactPermissionRef(db, user.id, sender))).data(),
        sender);
      if (permission && await catchWithdrewAllWhatsapp((ref) => tx.get(ref),
        db, permission)) return stop("optedOut");
    }
    return {
      kind: "ready",
      content: {whatsapp: {template: whatsapp.template,
        variables: whatsapp.variables}},
      recipient: {email: null, phoneE164},
      askedForWhatsapp: true,
    };
  },
  billedTo: async () => "us",
};
