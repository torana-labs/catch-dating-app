import {logger} from "firebase-functions/v2";
import type {
  MetaTemplateDraft, MetaTemplateSnapshot, MetaWhatsappProvider,
} from "../../platform/delivery/organizerWhatsappProvider";
import type {OrganizerSenderConnectionDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {BRAND} from "../../platform/generated/brand";
import {CATCH_TEMPLATES} from "./catchMessaging/catchTemplates";
import {errorFacts} from "../../platform/callables/hiddenCause";

// The messages every connected WhatsApp number needs before it can carry
// what we send guests: a receipt, a refund, a renewal, a payment request.
// WhatsApp approves wording per account, so each is added to the organizer's
// own. They carry our catalog's variables and say what it says, but never
// that we send it for the organizer: here the organizer's own number is the
// sender. WhatsApp refuses a message that starts or ends with a variable,
// punctuation or not, so each closes in words.

/** The guest messages. The catalog's others are ours to hosts, never theirs. */
const BODIES = {
  guest_payment_receipt: "Hi {{first_name}}, {{organizer_name}} received " +
    "your payment of {{amount}} for {{item_name}}. Reference: " +
    "{{reference}}. Keep this message as your receipt.",
  guest_refund_receipt: "Hi {{first_name}}, {{organizer_name}} refunded " +
    "{{amount}} of your payment for {{item_name}} ({{refunded_total}} " +
    "refunded in all). Your bank or card provider decides when it reaches " +
    "your account.",
  host_membership_renewal_reminder: "Hi {{first_name}}, it's time to renew " +
    "your {{plan_name}} membership with {{organizer_name}} ({{amount}}). " +
    "Renewal date: {{renewal_date}}. Open {{renew_link}} to renew.",
  event_payment_request: "Hi {{first_name}}, {{organizer_name}} is offering " +
    "you a spot at {{event_name}}. Pay them {{amount}} at {{pay_link}} by " +
    "{{pay_by}} to take it.",
} as const;

export type StarterMessageName = keyof typeof BODIES;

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

function draft(name: StarterMessageName): MetaTemplateDraft {
  const {language, variableNames} = CATCH_TEMPLATES[name].snapshot;
  return {name, language, category: "UTILITY", body: BODIES[name],
    examples: Object.fromEntries(variableNames.map((variable) => {
      const example = EXAMPLES[variable];
      if (!example) throw new Error(`${variable} has no sample value.`);
      return [variable, example];
    }))};
}

export const STARTER_MESSAGES: readonly MetaTemplateDraft[] =
  (Object.keys(BODIES) as StarterMessageName[]).map(draft);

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
        {name: template.name, error: errorFacts(error)});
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
