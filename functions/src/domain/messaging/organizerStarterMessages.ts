import {logger} from "firebase-functions/v2";
import type {
  MetaTemplateDraft, MetaTemplateSnapshot, MetaWhatsappProvider,
} from "../../platform/delivery/organizerWhatsappProvider";
import type {OrganizerSenderConnectionDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {BRAND} from "../../platform/generated/brand";
import {CATCH_TEMPLATES} from "./catchMessaging/catchTemplates";

// The messages every connected WhatsApp number needs before it can carry
// what we send guests: a receipt, a refund, a renewal, a payment request.
// WhatsApp approves wording per account, so each is added to the organizer's
// own. The wording is our catalog's, without the sentence that says we send
// it for the organizer: here the organizer's own number is the sender.

/** The guest messages. The catalog's others are ours to hosts, never theirs. */
const STARTER_NAMES = [
  "guest_payment_receipt", "guest_refund_receipt",
  "host_membership_renewal_reminder", "event_payment_request",
] as const;

export type StarterMessageName = typeof STARTER_NAMES[number];

/** What WhatsApp's reviewers read where each variable goes. */
const EXAMPLES: Record<string, string> = {
  first_name: "Asha",
  organizer_name: "Lantern Walks",
  item_name: "Saturday lantern walk",
  event_name: "Saturday lantern walk",
  plan_name: "Monthly pass",
  amount: "₹500",
  refunded_total: "₹500",
  reference: "LW-1042",
  pay_by: "6:00 PM on Friday",
  renewal_date: "1 March 2027",
  pay_link: `${BRAND.web.origin}/pay/example`,
  renew_link: `${BRAND.web.origin}/renew/example`,
};

function ownNumberWording(name: StarterMessageName): MetaTemplateDraft {
  const {snapshot, text} = CATCH_TEMPLATES[name];
  const wording = text(Object.fromEntries(snapshot.variableNames.map(
    (variable) => [variable, `{{${variable}}}`])));
  const parts = wording.split(new RegExp(
    ` ${BRAND.name} sends this [a-z]+ on their behalf\\.`, "u"));
  if (parts.length !== 2) {
    throw new Error(`${name} no longer says once who sends it.`);
  }
  // WhatsApp refuses a message that ends in a variable.
  const body = parts.join("").replace(/\}\}$/u, "}}.");
  return {name, language: snapshot.language, category: "UTILITY", body,
    examples: Object.fromEntries(snapshot.variableNames.map(
      (variable) => {
        const example = EXAMPLES[variable];
        if (!example) throw new Error(`${variable} has no sample value.`);
        return [variable, example];
      }))};
}

export const STARTER_MESSAGES: readonly MetaTemplateDraft[] =
  STARTER_NAMES.map(ownNumberWording);

type StarterRecord =
  NonNullable<OrganizerSenderConnectionDocument["starterMessages"]>;

/** A message WhatsApp refused to take is offered again after this long. */
const RETRY_AFTER_MS = 60 * 60 * 1000;

/**
 * Adds the starter messages an account lacks, and says how each stands.
 *
 * One already there under the same name and language is left alone: ours
 * reads "added", other wording reads "kept". One we added that the organizer
 * then deleted stays deleted. One WhatsApp refuses reads "failed", never
 * stops the others, and is tried again an hour later.
 * @param {object} params The account, its templates and what was recorded.
 * @return {Promise<object>} What was added, how each stands, and when the
 * last attempt was; `triedAt` is null when nothing was tried.
 */
export async function addStarterMessages(params: {
  provider: Pick<MetaWhatsappProvider, "createTemplate">;
  accessToken: string;
  wabaId: string;
  current: readonly MetaTemplateSnapshot[];
  recorded: StarterRecord;
  lastTriedMillis: number;
  nowMillis: number;
}): Promise<{
  added: MetaTemplateSnapshot[]; record: StarterRecord; tried: boolean;
}> {
  const {provider, accessToken, wabaId, current, recorded} = params;
  const waiting = params.nowMillis - params.lastTriedMillis < RETRY_AFTER_MS;
  const results = await Promise.all(STARTER_MESSAGES.map(async (template) => {
    const there = current.find((item) => item.name === template.name &&
      item.language === template.language);
    const before = recorded[template.name as StarterMessageName];
    if (there) {
      return {name: template.name, state:
        there.bodyText === template.body ? "added" : "kept"};
    }
    if (before === "added" || (before === "failed" && waiting)) {
      return {name: template.name, state: before};
    }
    try {
      const created = await provider.createTemplate(
        {accessToken, wabaId, template});
      return {name: template.name, state: "added", created};
    } catch (error) {
      logger.warn("WhatsApp did not take a starter message.",
        {name: template.name, error});
      return {name: template.name, state: "failed", tried: true};
    }
  }));
  return {
    added: results.flatMap(({created}) => created ? [created] : []),
    record: Object.fromEntries(results.map(({name, state}) =>
      [name, state])) as StarterRecord,
    tried: results.some(({created, tried}) => created || tried),
  };
}
