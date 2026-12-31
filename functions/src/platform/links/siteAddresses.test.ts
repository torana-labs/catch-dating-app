import assert from "node:assert/strict";
import {readFileSync, readdirSync} from "node:fs";
import {join, relative, resolve} from "node:path";
import test from "node:test";
import {BRAND} from "../generated/brand";

type Listed = Record<string, [count: number, reason: string]>;

/**
 * Every place the backend writes an address on our public website without the
 * shared link system. A message that sends someone to our site uses
 * `issueLink` (siteLinks.ts). Anything else is listed here, with how many
 * times the file names our site and why it isn't a tracked link.
 *
 * This finds code that builds an address. It doesn't notice a new message that
 * imports a helper from a listed file, such as `eventUrl` in
 * `domain/messaging/approvalNotifications/model.ts`, and sends what it returns.
 */
const SENT_UNWRAPPED: Listed = {
  "domain/events/inviteLinkStore.ts": [1, "Builds the invitation's own address, which is a site link when INVITE_SITE_LINKS_ENABLED is on."],
  "domain/messaging/approvalNotifications/model.ts": [1, "The plain address an approval shows while its site links are off, or when one can't be made."],
  "domain/events/inviteLinks.ts": [2, "The page an older invitation address forwards to, after its open is counted."],
  "surfaces/website/commands/createPromotionKit.ts": [1, "An invitation the organizer shares themselves; the invite row counts its opens."],
  "domain/forms/organizerEventOffers/callables.ts": [1, "A payment offer. The sign-in on the offer page is recorded instead."],
  "domain/forms/organizerEventOffers/eventOfferService.ts": [1, "A placeholder that checks an offer message's length. It is never sent."],
  "domain/forms/organizerFormResponses.ts": [1, "The form address an organizer copies. Its source code already counts where answers come from."],
  "domain/live/eventSuccess/operations/rcsProtocol.ts": [1, "A live event update. The address holds a private key, so nothing else may store it."],
  "domain/live/eventSuccess/operations/smsProtocol.ts": [1, "A live event update. The address holds a private key, so nothing else may store it."],
  "domain/live/eventSuccess/operations/whatsappTemplate.ts": [2, "A live event update. The address holds a private key, so nothing else may store it."],
  "domain/messaging/eventRunUpdates/eventRunUpdateMessage.ts": [1, "The event's own page, in a live event update. Knowing who opened it changes nothing we do."],
  "domain/messaging/eventNotices/words.ts": [1, "The guest's own event page, in a notice about it. Knowing who opened it changes nothing we do."],
  "domain/messaging/cityOpeningMessage.ts": [1, "Our home page for the city someone asked about, in a one-time WhatsApp message. We don't track who opens it."],
  "domain/messaging/hostMembershipRenewals/renewalReminderMessage.ts": [1, "Opens the member's app. The app claims this address and not /go/."],
  "domain/payments/money/billNotices.ts": [1, "A bill to an organizer. Knowing who opened it changes nothing we do."],
  "surfaces/website/commands/agentDoor/reads.ts": [1, "The billing page, given to an organizer's own assistant when it asks."],
  "surfaces/website/commands/agentDoor/mcp.ts": [1, "An approval page, given to an organizer's own assistant when it asks."],
  "surfaces/website/commands/eventReviewLink.ts": [1, "A Host page, given to the organizer who just drafted the event."],
  "surfaces/admin/marketingOps.ts": [4, "Our domain, written in public social posts. A post has no single recipient, and staff upload it by hand."],
  "surfaces/admin/marketingWeek.ts": [1, "The event's page, which staff open from a button in Admin. It isn't put in a post."],
  "domain/messaging/catchMessaging/inboundRouter.ts": [2, "Not yet: a reply to someone who nominated an organizer, naming our site and the new listing's page."],
};

/** Files that name our site for something other than sending someone there. */
const NOT_SENT: Listed = {
  "platform/links/siteLinks.ts": [2, "The shared link system itself."],
  "domain/sales/outreachLinks.ts": [1, "Finds our own links in a draft's text."],
  "domain/messaging/organizerStarterMessages.ts": [2, "Sample links for WhatsApp's reviewers. No guest gets them."],
  "domain/payments/stripe.ts": [3, "Where the payment provider returns the browser."],
  "domain/forms/offerPayments/offerPaymentRuntime.ts": [2, "Where the payment provider returns the browser."],
  "domain/forms/formPayments/formPaymentRoutingRuntime.ts": [2, "Where the payment provider returns the browser."],
  "domain/payments/hostMemberships/prepaidRuntime.ts": [2, "Where the payment provider returns the browser."],
  "domain/bookings/publicRegistration/runtime.ts": [1, "Our site, as payment providers ask for it."],
  "domain/bookings/publicRegistration/returnSurface.ts": [1, "Where the payment provider returns the browser."],
  "surfaces/website/commands/agentDoor/door.ts": [3, "The assistants' sign-in address and allowed hosts."],
  "domain/organizers/customDomains/domainPolicy.ts": [2, "Names an organizer's own domain may not use."],
  "domain/live/eventRehearsal/handlers.ts": [1, "The base address of a rehearsal's own pages."],
  "domain/supply/takedownRequests/intake.ts": [1, "Checks a reported page is ours."],
  "domain/sales/waitlist/joinWaitlist.ts": [4, "The sites allowed to call us, and the source we record."],
};

const OUR_SITE = new RegExp("brandWebUrl\\(|BRAND\\.web\\.(?:origin|wwwOrigin|domain)\\b|" +
  `https?://(?:www\\.)?${BRAND.web.domain.replaceAll(".", "\\.")}`, "gu");

const root = resolve(process.cwd(), "src");

/** Handwritten files the Functions ship: no tests, helpers or generated code. */
function sources(folder: string): string[] {
  return readdirSync(folder, {withFileTypes: true}).flatMap((entry) => {
    const path = join(folder, entry.name);
    if (entry.isDirectory()) return entry.name === "generated" ? [] : sources(path);
    return entry.name.endsWith(".ts") && !/\.test\.ts$|[tT]est(?:Fixtures?|Harness|Support|Db|Data|Validators)/u.test(entry.name) ? [path] : [];
  });
}

/** What differs between the addresses found and the ones listed. */
function differences(found: Map<string, number>, listed: Listed): string[] {
  return [...new Set([...found.keys(), ...Object.keys(listed)])].sort().flatMap((file) => {
    const now = found.get(file) ?? 0;
    const [then] = listed[file] ?? [0];
    return now === then ? [] : now > then ?
      [`${file} names our site ${now} times, ${then} listed. If this address goes out in a message, make it with issueLink. If not, list it with the reason.`] :
      [`${file} names our site ${now} times, ${then} listed. Lower the count, or remove the entry.`];
  });
}

test("a new address fails, and so does an entry that matches no code", () => {
  const listed: Listed = {"a.ts": [1, "Listed."]};
  assert.deepEqual(differences(new Map([["a.ts", 1]]), listed), []);
  assert.match(differences(new Map([["a.ts", 2]]), listed).join(), /^a\.ts names our site 2 times, 1 listed\. If this/u);
  assert.match(differences(new Map([["a.ts", 1], ["b.ts", 1]]), listed).join(), /^b\.ts names our site 1 times, 0 listed\. If this/u);
  assert.match(differences(new Map(), listed).join(), /^a\.ts names our site 0 times, 1 listed\. Lower/u);
});

test("every address on our site is a site link or has a reason not to be", () => {
  const found = new Map<string, number>();
  for (const path of sources(root)) {
    // A comment can mention an address without anyone receiving it.
    const code = readFileSync(path, "utf8").replace(/\/\*[\s\S]*?\*\/|^\s*\/\/.*$/gmu, "");
    const count = [...code.matchAll(OUR_SITE)].length;
    if (count > 0) found.set(relative(root, path), count);
  }
  const listed = {...SENT_UNWRAPPED, ...NOT_SENT};
  assert.equal(Object.keys(listed).length, Object.keys(SENT_UNWRAPPED).length + Object.keys(NOT_SENT).length,
    "a file is in both lists");
  assert.deepEqual(differences(found, listed), []);
});
