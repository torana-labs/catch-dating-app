---
doc_id: marketing_website_architecture
owner: marketing_website
status: active
---

# Marketing Website Architecture

This document owns the code organization and refactor target for the public
React marketing website in `website/`. Use `docs/web_surface_architecture.md`
for domains, deploy targets, CI/CD, and cross-surface hosting boundaries. Use
`design/website/routes.json` for the route-first contract and
`design/website/components.json` for the component-first registry.

## Next.js public rendering migration

`website/app/[[...path]]/page.tsx` is the Next.js App Router entry for the
public site. `src/app/next` adapts the existing feature pages, Router query/hash
state, pending-action protection and per-provider TanStack Query client. Reuse
existing content, primitives and layouts; do not introduce a second design
system. Authored Host/legal pages render without catalog access. Discovery,
organizer, claim and event pages receive current server-authorized DTOs.
Production has served this Next render on Cloud Run since 20 October 2026,
released through the `Website Release` train. A bad release goes back to the
previous one
([release operations](release_operations.md#website-rollback-to-the-previous-release)).

`src/server/publicCatalog.ts` reads only the public page read models
(`organizerPublicPage`, `eventPublicPage`, `cityPlans`, `organizerDirectory`)
with an eight-second read deadline, and validates every document against its
contract before serialization. The claim search and the sitemap read one
`organizerDirectory` document per open city, not every organizer page. It never reads
`organizers`, `events`, `externalEvents` or `reviews`: Functions decide
publication when they build the pages (`functions/src/surfaces/website/publicPages`), so
synthetic, withdrawn, suppressed, archived and non-live-market records,
contact information, owner identities and arbitrary raw objects never reach
the website. Admin SDK access is not publication authority. External events
retain outbound-only booking capabilities. The Next validator adapter compiles
the same generated schemas as repository checks, with parity tests, without
the CLI dependency-discovery loader.

Firebase Hosting's CDN caches public organiser, event and city-aware discovery
pages (`/`, `/explore/`, `/cities/`, `/organizers/…` and `/events/…`) for up to a minute:
they send `Cache-Control: public, s-maxage=60`. The organiser page is meant to
replace the link in organisers' Instagram bios, so repeat and shared visits
should not wait for a server render and two catalog reads. Hosting cannot purge
one page on demand, so the short window bounds how long an edit takes to reach
the cached HTML. Browsers do not keep these pages, because there is no
`max-age`. Hosting keys its cache on host, path and the full query string, so a
link with a unique tracking parameter, such as Instagram's `fbclid`, misses the
cache. The one warm production Cloud Run instance keeps those first visits from
waiting for start-up.
The proxy marks a page only after the publication preflight authorizes it.
`instrumentation.ts` turns the mark into the header only when the final status is
200, so a 404, 503 or post-preflight 500 stays `no-store`, and a missing hook
leaves pages uncached rather than caching an error. Home, Explore and the city
pages read their plans in the page, so a city that cannot be read renders its
own unavailable message and marks the render unavailable; the hook then sends
it as a 503 with `private, no-store` and `Retry-After: 30`, never a cached 200
([unavailable public reads](web_surface_architecture.md#unavailable-public-reads)). Claim, booking, follow,
signed-in, Host, legal, `/api/public-catalog`, `/api/home-catalog` and private page responses stay
`no-store`. Signed-in and follow state load in the browser. React cache only
deduplicates a render's reads; there is no server-side cross-request snapshot or
ISR fallback. The only shared read is one every two minutes per instance for the uptime
check's `/api/public-catalog` calls (see
[web surface architecture](web_surface_architecture.md#unavailable-public-reads)). The request gate checks
availability, organizer aliases and missing live-route statuses before streaming
(including RSC, where a late `notFound()` otherwise retains HTTP 200); the render independently
reauthorizes its data. This currently costs two bounded reads for those pages.
A failed preflight returns 503; a failure after that preflight can still surface
as Next's uncached 500. The read-only gRPC fault acceptance test permits the
three preflight queries, then rejects render queries and verifies that exact
500/no-store response without stale content. Neither error authorizes stale
content or a false 404.
As soon as a page loads, the browser checks live status through the uncached
`/api/public-catalog`. That check removes withdrawn content and structured data
at once, even when the HTML came from the CDN. Only the cached HTML, which
crawlers and readers without JavaScript see, can lag by up to 60 seconds. The
browser then refreshes every 25 seconds and on focus. A confirmed snapshot is
withheld 30 seconds after its server read, or on transport failure. The
snapshot inside cached HTML may be up to the CDN window older before the load
check answers. Refresh requests time out after eight seconds so a later focus
can recover without reloading. Booking price/capacity authority stays in
existing Functions.
The standalone lifecycle suite also verifies HTML/RSC/data/sitemap withdrawal
across two instances copied outside the checkout, refusal of a missing organizer
directory and unavailable readers.

Next owns initial canonical/social metadata, escaped Organization/Event JSON-LD,
robots and a live index-policy-filtered sitemap. Generated organizer snapshots
are replaced with an empty module in the Next graph; only request-authorized
DTOs populate public pages. Reveal styling keeps
initial HTML visible with JavaScript disabled. The consent banner supplies
viewer-independent initial HTML; hydration reconciles local consent without
delaying the first paint or escalating an existing choice. Legacy Host redirects remain
301 and preserve queries before destination anchors.

### Private pages

The pages a private link or a sign-in opens, such as `/join`, `/booking`,
`/offer`, `/rsvp`, `/f`, `/account`, `/host/home` and `/host/billing`, are marked
`"renderedBy": "private-page"` in `design/website/routes.json`. Their addresses
can carry a credential, so the server learns only which page an address opens:

- `website/src/app/privatePages.ts` maps an address to its page. The proxy
  rewrites it to `/private-page/<page>`, without its path, query or token, and
  sets `private, no-store`, `noindex, nofollow` and `no-referrer`.
- `website/app/private-page/[family]/page.tsx` is built once per page at build
  time and never runs for a request, so its HTML and page data cannot hold a
  credential. It carries the page's own title, description, general address and
  fixed preview card from `privatePageMetadata.ts`.
- `website/src/app/next/PrivatePage.tsx` draws the loading state until Next has
  started in the browser, then reads the address there, loads that page's code
  and draws it. React Router serves these pages' path values.
- Browser error reporting never starts on these pages, and analytics and ad
  tags stay off the addresses `privateRoutes.ts` and `catchMeasurement.ts` name.

The request gate parses the actual Host authority. A host the site does not own
gets the same private page, whose `CustomFormDomainGate` opens the one form
bound to that domain or says the form is unavailable. It cannot read the public
catalog endpoint. `website/src/server/privatePageCache.test.ts` checks every
private address through the proxy, and `website/scripts/next/privatePagesCheck.mjs`
asks the packaged site for each one in the runtime acceptance run and the
container check. A new private page joins the route contract, `privatePages.ts`
and `PrivatePage.tsx`; the types and those checks refuse one without the others.

`tool/web/check_website_import_boundaries.mjs` recognizes Next entry and server
layers, parses imports and re-exports with the TypeScript AST, denies browser
imports of server modules/privileged packages (including `use client` entries), and keeps
the public projector's external imports explicitly bounded. Run the normal
marketing build;
`test:next-policy` is part of pretypecheck. `test:next-runtime` requires the
isolated local emulator and packaged server described in `website/README.md`.

### What a page loads

- **Layout.** The server cannot know a page's width, so its HTML says
  `data-size="auto"` and the stylesheet picks the phone, tablet or laptop
  layout on the site frame (`CatchRoot`, `CatchStack`, `CatchText`). The page's
  code measures the same width later and moves nothing. A stylesheet rule on
  `[data-size="compact"]` needs its `auto` twin; `catchSizeLayout.test.ts`
  fails without it. A part that differs on phones takes a prop that draws both
  versions (`compactText`, a notice's `wideOnly`), never a `sizeClass` check.
- **Code.** `PublicPage`, `PlaybookPublicPage` and `PublicProviders` are in
  every public page, so anything only some pages use is a `next/dynamic` part
  with its `import()` inside the call: Next then sends its code and styles with
  the pages that draw it. The try-it tools (`playbookLeadForms.ts`) and custom
  sections (`PlaybookSections.tsx`) work this way. The sign-in sheet loads when
  Sign in is pressed, and the phone number check when a phone field is touched
  (`loadCatchPhone`); until it arrives a plain length check stands in, and the
  server always runs the full one.
- **Pictures.** See `marketing_app_media_pipeline.md`, Smaller copies.
- **Fonts and the next page.** `app/layout.tsx` preloads the two faces the
  first screen uses. `NextPageHints` lets the browser fetch a host, product or
  pricing page while its link is touched or pointed at, for that one click.
  Those pages stay uncached, because their founding places are read per visit.

## Canonical public chrome

`shared/site/PublicSiteChrome.tsx` owns `PublicSiteHeader`, `PublicSiteFooter`
and `PublicPageFooter` for marketing, discovery, directory/listing, public event
detail, claim, Host product/application, legal/help and 404 pages.
`PublicSiteHeader` is the system's site top bar (`CatchTopBar variant="site"`)
and the one header on every public route, Explore and the city pages included.
Left: the wordmark (`CatchWordmark`, the display voice at 78% width) and the
page links. Right: the page's actions, a setting such as the city picker, the
one primary action, and last the visitor's account entry ("Sign in" or
"Account"). Under 600px the links and the account entry move into the phone
menu, and a sub-brand steps under the wordmark. The account entry comes from
`SiteAccountProvider` (`features/account`) through
`SiteAccountActionProvider`.

The header has three variants (the playbook kit's `KitHeader`), and every page
picks one explicitly:

| Variant | Bar | Routes |
|---|---|---|
| `guest` (default) | What's on, New to the city (on a page with a city), Safety and For hosts; Get the app (or Get notified) | home, Explore, city pages, `/cities/`, the discovery pages, organiser pages, event pages, account, legal and help pages, 404 |
| `host` | What's on, the For hosts menu, Pricing and Help; a WhatsApp link; Start free trial | `/host/`, every playbook host page (the organiser types, product pages, ways in, About, Safety, `/programmes/`), `/host/home/`, `/host/billing/`, `/host/agents/`, `/weddings/`, `/claim/` and `/claim/:listing/`, the demo continuation |
| `minimal` | the wordmark, and one quiet Help link (`OneJobHelp`) on the booking, invitation, offer, event update, rehearsal and demo pages | one-job flows on the site chrome: `/agents/connect/`, `/host/events/review/`, `/booking/…`, `/invite/…`, `/offer/`, `/f/…` |

The bar opens pages, never a section of the current one (navigation proposal,
15 Nov). The For hosts menu is the canvas's (`KitHeader` with nav `hosts`,
the sitemap board's "For hosts menu open"): a `CatchNavMenu` with titled
columns, Product (Catch for hosts and the nine product pages), By format
(nine organiser type pages), By organisation (venues, facilities, teams,
colleges, creators, brands), Programmes (weddings and `/programmes/`) and
Where you are (first event, switch, demo night, claim and the walkthrough).
The board's featured cards are left out: their targets (the trial, compare
and pricing) are on the bar or not built. `content/site.ts` owns the
columns; `playbookPages.test.ts` holds every link to a page that renders and
every shipped playbook page to a link from the menu, the host footer or
`/host/`. The host bar's Resources menu holds the host playbooks, the no-show
calculator, the event page from a link, Refer a host and Help. A header group
with a single page draws a plain link, and an empty group is left out. `CatchNavMenu`
renders nothing under 600px, so the phone menu lists its pages after the
links, with a divider before each column. What's on is conditional on
`showWhatsOn` (default shown); a city with no events in the coming month
hides it, and so does one with nothing in the next two weeks. A city's pages point it at their own Explore with
`whatsOnHref`, and pass their new-to-the-city page as `newToCity` (the
canvas guest bar's "New to Mumbai") when it renders (`cityDiscoveryLinks`
in `features/discovery/model/discoveryModel.ts`). For hosts on guest pages stays a
plain link to `/host/`, the canvas's quiet link. Links name only routes in
`design/website/routes.json`. `/playbooks/`,
`/tools/no-show-calculator/` and `/tools/event-page-from-link/` are in the
host footer's Resources column too. The other agreed future paths
(`/stories/`, `/compare/`) join the menu and the host footer when the pages
ship.
Every "Get the app" link off the homepage (`guestAppHref`, the guest header's
action, the guest footer's Explore link, the city and event chrome) goes to
`/app/`; the homepage's own header and dock keep their in-page `#app` band.
An optional offer strip (`CatchOfferBar`, persistent, no dismiss) sits above the
bar when a page passes `offer`, as host pages do for the founding places
(below). It is one flat, centered line from edge to edge with a plain link, as
the website playbook draws it, never an inset panel. An optional breadcrumb row
(`CatchBreadcrumbRow`) sits below the bar when a page passes `breadcrumbs`, as
host billing does (For hosts, Billing). The event page draws none, because it
would repeat the event's name above the heading; the Next render still states
its trail (What's on, the organiser's city when its page is open, the event) as
BreadcrumbList JSON-LD. A product page may still pass its own name,
sections and action, as the host landing ("Catch for hosts", its sections and
Start free trial) and weddings do.

`PublicSiteFooter` is the one site footer, `CatchSiteFooter` on the ink band,
in `guest` or `host` columns (`KitFooter`), each link flush with its column
title on one row rhythm, then the wordmark with the tagline on its baseline and
the operator line. Guest: Explore (What's on, the city's New to the city,
Safety, Get the app), Cities, Hosts (with Weddings) and Help and legal; a
page that knows its city (home, Explore and the city pages, `/cities/`, the
discovery pages) adds "Things to do in <city>", its format pages that
render (`cityFormatPageStatus` says `page`, indexed or not), after Explore.
Host, on every host page: the canvas's five (`KitFooter` host columns, as
the product pages v2 drew them), Product (the product pages), Hosts by
format (every organiser type page), Get started (the start page, pricing,
first event, switch, the demo night, claiming a page, weddings, programmes),
Resources (Forms, the
host playbooks, the no-show calculator, the walkthrough, Help) and the brand's column (What's on, About, Safety,
Contact, the report link and the legal links), from
`siteFooterCopy.host.columns`. Help and legal, and the brand's column, list a
quiet "Report or remove a listing" link to the `/listings/request/` form
after Contact. The last column ends with Privacy choices. A page may still
pass its own `columns` (a playbook page's `footer.columns`, the kit's
KitFooter `cols`), but no page does. The help band leads the footer on every guest and host page
("We reply on WhatsApp, usually within an hour.", with the WhatsApp link and,
on host pages, Book a walkthrough to the `/host/walkthrough/` request form);
one-job flows (booking, invitation, the demo continuation) turn it off, and ad
landing pages will too. It states no hours. A product page (host,
weddings) may name itself in the wordmark and give its own line. Home, Explore
and the city pages, the host landing, billing and application, weddings, the
account page, legal, help, 404, the claim page, organiser pages and event
pages all end with it; its copy comes from `siteFooterCopy` in
`content/site.ts`.

The organiser page (`/organizers/<slug>/`, claimed or generated) and the event
page (`/events/<id>/`) carry `PublicSiteHeader` and end with `PublicSiteFooter`
below their main (owner decision, 14 Nov 2026: visitors arrive from shares and
search and get somewhere to go next). An organiser page served on the
organiser's own domain will keep the boards' short footer, `PublicPageFooter`
with its default links (Privacy, Terms, For organisers and Help), so it reads
as the club's page; custom domains are not served yet. The public form and
offer pages render `PublicPageFooter` below their reading layout with the site
and legal links and the operator line. Import them from
`shared/site`.
The import scanner permits only `PublicSiteChrome.tsx` and its focused test to
read resolved `content/site.ts`; arbitrary shared UI and every route-specific
content import remain rejected by scanner self-tests. Transactional/private
shells keep their existing composition and authority.

## Playbook pages (the redesign)

The redesign's pages (`design/source_packs/website-playbook`) are content,
not code. Every path from the sitemap board is registered now as a
`contentFamily` route in `design/website/routes.json`, matching
`website/src/features/playbook/model/playbookRoutes.ts`: 41 single pages and 5
families (`/host/first-event/:plan/`, `/stories/:slug/`, `/compare/:slug/`,
`/playbooks/:slug/` and `/lp/:campaign/`). The sitemap board's two city
families are discovery pages instead (below). A route renders only once its
page is in its section's index; until then it is a clean 404, as is a page
that uses a section or option no kit component draws yet
(`features/playbook/model/playbookBindings.ts`).

- **Contract.** `content/playbook/playbookContract.ts` is the one spec for the
  page types, the browser-safe validator and `playbookPage.schema.json`
  (generated from it and held equal by its test, with Ajv parity fixtures).
  A page has a `meta` block, a header and footer variant, and sections of the
  kit's types: hero, tiles, split, timeline, checklist, story, pricing, faq,
  cta, cards, tabs, table, article, screen, flow and custom. Grounds are
  `Ground` names; actions go to a route id, a family page's content key, an
  anchor or a WhatsApp message; media is a capture slot, an illustrative
  screen card, a photo asset or a QR code; card grids name a read model.
  A hero's photo or `links` card stands inside its panel beside the copy; a
  capture hangs from the panel's foot. The `newToCity` destination goes to the
  new-to-the-city page of the city the visitor chose (the featured city until
  then), and its label may name it as `{city}`.
  Copy never holds `[placeholders]`, hex colours or the brand name (write
  `{{brand.name}}`), and every numeric proof cites a footnote.
- **Show-when-live.** A section or an action may name its feature's product
  brief status (`built`, `partly`, `new` or `tryIt`, with a `statusNote` on a
  section). Only `built` (the default) parts render: `livePlaybookPage`
  strips the rest before the render, the structured data and the static
  heads, and a live link to a hidden section fails validation. The product
  pages v2 (18 Nov 2026) keep their Partly and New features and every
  try-it band, button and closing tool form (`requestKind: "tool"` with
  `input` url, text or file, which no slot sends until its command is
  website-ready) hidden this way until each ships; flipping one is a
  content PR that sets it `built`.
- **Indexing.** `meta.noindex` is the page's one approval flag. Every page
  starts `true`, so it is `noindex, follow` and out of both sitemaps; the
  owner's approval is the PR that sets it `false`. Ad landing pages stay
  noindex whatever it says. routes.json marks these routes
  `owner-approval` for indexing and the sitemap.
- **Product pages v2.** How it works (`/how-it-works/`), Your page
  (`/product/your-page/`), Bookings and memberships
  (`/product/bookings-and-memberships/`), Messages and growth
  (`/product/messages-and-growth/`), The room (`/product/the-room/`), Running
  the event (`/product/running-the-event/`), Guest records
  (`/product/guest-records/`), Reports and payouts
  (`/product/reports-and-payouts/`) and Forms (`/product/forms/`) replace the
  #1983 pages on the owner-approved canvas; their addresses follow their
  titles (owner, 18 Nov 2026). The #1983 paths (`/product/bookings/`,
  `/messages/`, `/guests/`, `/reports/`, `/night/` and `/door/`, each with
  anything under it) answer 301 straight to their final page, with no
  chain, in Hosting (routes.json redirects), the preview config and the Next
  proxy (`retiredMarketingRoutes.ts`), keeping the query. The room and
  Running the event are new and stay noindex until the owner approves them;
  the other seven keep the indexing the #1983 pages had. Each page takes one
  colour (coral, indigo, yellow, magenta, mint, pink, sky); sky and the soft
  tile tints (`coralSoft` … `skySoft`, tiles only) are canvas-owned tokens
  imported by `tool/design/playbook/import_kit_tokens.mjs`.
- **Demo nights.** `/host/demo/` starts a practice session on the spot: the
  `demoNights` custom section (`features/demoNight`) offers a quiz, a run and
  a supper. A tap runs the plan-a-night flow (`features/tryIt/model/nightPlanFlow.ts`)
  with that night's format and size, then starts the session by itself; only a
  first-time visitor sees the name, city and phone steps. Phones join as
  different sample guests by QR code, and the visitor moves the night along
  from the page through the Host app's own practice callables. The personal
  demo form stays below it, for bigger organizers.
- **Ask Outmore.** `features/askOutmore` puts an Ask button after the
  questions on `/host/`, every host and product page, `/pricing/` and
  `/weddings/`. It is off (`askOutmoreEnabled` in `content/askOutmore.ts`),
  and the conversation's code loads only on the first press. The Function
  answers from `functions/src/platform/generated/askOutmorePassages.ts`, a
  copy of these pages' text: after changing any page's words run
  `node tool/marketing/generate_ask_outmore_passages.mjs`
  (`content/askOutmorePassages.test.ts` fails until you do). Questions no
  page answers are listed in Admin, Website questions; add each one, with the page
  that now answers it, to
  `functions/src/surfaces/website/askOutmore/questions.ts`. To switch it on:
  publish the privacy policy's line, set `enabled`, `decisionId` and
  `privacyNoticeRef` in `functions/src/domain/sales/askOutmore/policy.ts`,
  deploy the Functions, the Firestore rules and the indexes, then set
  `askOutmoreEnabled` and release the website.
- **AI assistants.** `/product/ai-assistants/` tells hosts they can connect
  their own AI assistant: what it can do, what always waits for the person,
  what it never can, and the connector address. Its promises are held to the
  command catalog by `features/agents/model/aiAssistantsPage.test.ts`. It
  links the signed-in `/host/agents/` page and stays noindex until the owner
  approves it.
- **Rendering.** `features/playbook/ui/PlaybookPage.tsx` draws the site header in
  the page's variant (with its breadcrumbs, its own action and the
  founding-host offer strip while that market's public counter is open), each
  section through its `@catch/web-ui` component (`PlaybookSections.tsx`), and
  the site footer with the page's footnotes. Next renders the copy on the
  server with the page's metadata and FAQPage and BreadcrumbList JSON-LD
  (`app/next/PlaybookPublicPage.tsx`).
- **Tools, guides and the guest app page.** `/tools/no-show-calculator/` is
  the `noShowCalculator` custom section (`features/marketing/ui/NoShowCalculator.tsx`):
  the host's own places, events a month, ticket price (or a free event's
  cost per head) and no-show rate, with a what-if rate they slide. It states
  no rate, benchmark or result of its own; its fee line is
  `content/pricing.ts`'s. Reports and payouts' "Enter three numbers" is
  `lastEventReport` (`features/marketing/ui/LastEventReport.tsx`),
  the numbers-only path of its try-it tool (owner, #2062 C7 option c): the
  host's tickets sold, ticket price and how many came, and the fee they say
  their current tool charges (a percentage and/or an amount per ticket),
  worked out in the page into ticket sales, show-up rate, the fee from
  `hostFeeQuote` and the difference, with no sign-in, request or storage. It is the
  second way (`alternative`) through the page's `try` split, behind a switch
  (`features/playbook/ui/LeadAlternative.tsx`) over the export upload, a `file` tool form whose slot
  draws `features/pastSalesTryIt`: after the try-it phone step the visitor's
  export goes to `sales.import-past`, which previews the night's report and
  fee comparison (asking for the columns when it cannot tell them apart, and
  saying why when attendance, returning guests or the fee cannot be worked
  out), then saves it to their private profile with the same key and the
  preview's hash. The file goes only to that command. `/playbooks/` and the `playbook_guide` pages
  (`run-club`, `supper-club`, `quiz-night`, `racket-sports`) are `article`
  pages with one pricing line in the closing band, linking `/pricing/`, and no
  typed fee figures. Each guide's topics are its article's sections; `stage`
  names the part of the night a topic opens, and the card beside the text
  offers the trial and the format's own page. `/safety/` quotes the terms'
  "Your conduct and content" on white cards, held word for word by
  `playbookPages.test.ts`.
  `/app/` is the `appLaunchNotice` custom section: the homepage's launch
  notice (`features/marketing/controllers/useAppNoticeController.ts`, joinWaitlist with
  `notice: appLaunch`, consent `app-launch-whatsapp-v1`) with a city picker.
  Ticking new plans asks what they would go to; chips picked follow as a
  `city_alerts` lead, the one request that takes interests.
  All are indexed (owner, 19 Nov 2026). A page may be on a family route
  (`familyRouteIds` in the validation context); actions still name a family
  page by its content key.
- **Is it right for you.** `/host/is-it-right-for-you/` (`host_fit`) states the
  fee, trial, GST, limits, who the product suits and who it does not,
  in plain sentences for hosts and the AI assistants they ask. Each fact must
  hold in the code: `playbookPages.test.ts` checks its fee and trial against
  `content/pricing.ts`, its event size against the contracts, and its guest
  app line against the store links. It says hosting is open across India and
  names no city (owner, 31 Dec 2026). GST, Razorpay and the messaging
  lines have no such check, so update them and the table's `checked` date by
  hand. It is noindex until the owner approves it.
- **Shelved pages.** A page that is written but must not be served yet sits
  in its section's shelf (`shelvedResourcesPlaybookPages` in
  `content/playbook/pages/resources/index.ts`) instead of its index. No
  route resolves it, so it 404s in the Vite shell and in Next, gets no static
  head and stays out of both sitemaps; `playbookPages.test.ts` still
  validates it and holds it unlinked. `/stories/` is shelved, and its
  `cards` band with the `stories` source also draws nothing until
  `content/stories/hostStories.ts` lists a published story (a stories band
  with no story is a pending binding). To switch Stories on: add real
  stories to `hostStories.ts` with the organiser's written consent, real
  figures with their source and photos with rights
  (`content/stories/README.md`), add a `story_detail/<slug>` page per story
  to the resources index, move the `stories` entry from the shelf into
  `resourcesPlaybookPages`, link `/stories/` from the host footer's
  Resources column, and set `meta.noindex` false only with the owner's
  approval (decision 20: three real stories). Fictional stories and a
  sample story page live in `website/src/stories/fixtures/hostStories.ts`
  for Storybook and tests only.
- **Try-it tools.** A `tool` lead form (`requestKind: "tool"`, `input: "url"`)
  draws its page's try-it tool (`features/tryIt`): `playbookTryItTools` in
  `tryItModel.ts` names the tool for each page content key, and the tool
  draws only while its command is in `websiteReadyTryItCommands`. The steps
  every tool shares (the account step, the private profile, the wait, the
  problem, claiming in the Host app, and the five measured steps) are one
  frame: `tryIt/model/tryItFrame.ts`, `tryIt/controllers/useTryItFrame.ts` and
  `tryIt/ui/TryItFrame.tsx`; a tool adds only its input, its own questions and
  its result. Every tool
  runs the command layer's order: the link; a phone-verified Firebase user
  with App Check (surface `website`), asked for a brand name and a city only
  when they have no private profile yet; `workspace.ensure`; then the tool's
  command, previewed and applied with the same idempotency key and the
  preview's hash. The city picker offers the catalog cities where an
  organiser can be created (`surfaces.hostCreatable`, carried into the
  website's generated market catalog), which `workspace.ensure` checks
  again. Live now: Your page (`organizer.import-from-link`, a private
  organiser draft to claim), Bookings and memberships and
  `/tools/event-page-from-link/` (`event.import-from-link`, a private draft
  event with its name, date, start time and city) and Messages and growth
  (`promotion.create-kit`, a tracked `/invite/` link and QR code per place or
  person; it imports the event first, or uses the draft this tab made). Each
  result waits in the Host app for the same phone number, and nothing is
  published or sent. A tool that keeps something ends with `TryItComeBack`:
  until when it is kept (`getTryItDrafts`), "Send me the link on WhatsApp" and
  `/host/drafts/`, the private page that opens the same drafts with the same
  phone number on any device. The link goes from our own number only while
  `CATCH_WHATSAPP_DRAFTS_LINK_ENABLED` is on; until then the button opens the
  visitor's own WhatsApp with the link typed in. A page's try band, hero button and closing tool form go
  live together: its sections flip to `built`, its old closing band gives
  way to the tool's (renamed `start`), and `playbookPages.test.ts` lists it
  in `liveTryItPages`. The other product pages' try bands stay `tryIt`.
- **Links and forms.** `usePlaybookPageController.ts` turns destinations into
  links and tags every action for analytics. Links to `/host/start/` and
  `/pricing/` land on the host landing's bands through `playbookRouteAliases`
  until those pages ship. A lead form renders only once its slot in
  `playbookLeadForms.ts` is filled; a custom section only once its component
  is in `custom/`.

### Discovery pages

The city-by-format page (`/<city>/<format>/`, PlaybookCityFormat) and the
new-to-the-city page (`/new-to-<city>/`, PlaybookNewToCity) are bound to the
city's cityPlans read model, not authored: they are the `dataFamily` routes
`city_format` and `new_to_city` in routes.json, owned by `features/discovery`.
`matchDiscoveryRoute` (`discoveryModel.ts`) matches a website city and one of
the contract's format page slugs before the playbook pages, in
`server/publicRoute.ts` and the Vite shell. The route reads the city
(`readHomeCatalog`) and `discoveryRoute.ts` decides the rest: a format with no
organiser and no plan in the city is a 404, decided before the render
streams; a city that cannot be read, or has no format pages yet, renders the
page's unavailable state with a 503. A format page is indexed, and listed in
the Next sitemap (`server/discoverySitemap.ts`), only when the read model's
`formatPages[format].indexing` says `index, follow`; a new-to-the-city page
is indexed and listed for every website city, since the owner approved it
(18 Nov 2026). Neither has static output. The city's other pages link them only where
they render (`cityDiscoveryLinks`): the header's New to the city and the
footer's Explore and "Things to do in <city>" columns on home, Explore, the
city pages, `/cities/` and the discovery pages themselves, the homepage's
"New to <city>" tile, and its format cards and chips, which open the format
page when it exists and otherwise keep filtering with `?format=` or `?q=`. Indexing before a city launches is the read model's decision
too (`formatPageIndexingFor`, owner decision of 17 Nov 2026). Their closing
"Get new plans on WhatsApp" form, also on Explore, sends a `city_alerts` lead
through the site's lead client (`createSiteLeadSubmission`), which carries the
App Check token the lead intake requires.

### How to add a playbook page

1. Find the page's route in `features/playbook/model/playbookRoutes.ts` and its
   section (`host`, `product`, `resources` or `discovery`). Routes are
   registered already; do not edit routes.json, meta.json, the route checker
   or the shell.
2. Write the page as JSON in `website/src/content/playbook/pages/<section>/`,
   from its board in `design/source_packs/website-playbook/pages/`, with
   `"$schema": "../../playbookPage.schema.json"`. `id` is the content key: the
   route id, or for a family page the route id and its parameters joined with
   `/` (`story_detail/driftwood-bay-runners`). Resolve or remove every
   bracketed placeholder, map kit tones to grounds, name capture slots, and
   start with `"noindex": true`.
3. Add one entry to that section's `index.ts`:
   `key: {file: "page.json", load: () => import("./page.json")}`.
4. Run `npx vitest run --project=unit src/content/playbook src/features/playbook`
   from `website/`: every registered page is validated against the route,
   capture and anchor registries, its links must reach pages that exist, and
   a city family page must name a market city. Add a Storybook route story
   as `stories/PlaybookPages.stories.tsx` does, then run the marketing gates.
5. When a page needs something the contract or the kit lacks, ask the
   contract's owner; never draw it with raw elements or new CSS.

## Public content ownership

The consumer root previews upcoming events by city, explains optional Catch
Experiences, introduces organisers and hands business enquiries to Catch Host. The detailed sitemap, content destinations
and deleted page inventory are maintained once below in
[Public sitemap and conversion ownership](#public-sitemap-and-conversion-ownership).

Public organiser profiles retain Events, About and Reviews navigation. Catch
and external event cards precede About. Historical source events remain labelled
as evidence, not current booking inventory. Provider links, review gates,
claim policies and source provenance remain unchanged.

Claim submission requests ownership review. It does not grant publishing,
listing editing, owner replies, analytics or team permissions. Those capabilities
need separate authority design; claim approval still requires `profileComplete`.
Instagram control proof is not implemented, and marketing permission remains
separate from ownership. Removed concept promises are preserved only in Git
history, not in a runtime or test-only duplicate of the old pages.

### Owner view (#1109)

A claimed organiser's team manages its page in place, on the page itself
(`website/src/features/organizers/owner/`). Authority is the organiser's own
fields, the same ones every organiser command checks: the owner
(`ownerUserId`) is **owner**; hosts (`hostUserIds`) are **editor**, and see
only the parts the owner turned on for them. The view stores what each person
on the team may do, worked out from `hostPermissions` by
`x-page-capabilities` in `contracts/shared/organizer_permissions.schema.json`,
and each capability mirrors its
command: about through `updateOrganizer`, the photo order, owner links and short notes through
`manageOrganizerOwnerPage`, review replies through `setReviewResponse`, Pixel and GA4
through `get/setOrganizerTrackingSettings` (the page keeps them with the
owner, although the command accepts managers), and "Message followers"
through `manageOrganizerOwnerPage`, which reserves one of two sends per
calendar month (Asia/Kolkata) in `organizerFollowerMessageQuotas` and then
calls `createOrganizerPost`. Insights read 30 server-only `organizerInsights`
day documents that `rollupOrganizerInsightsDaily` writes each night from the
host analytics marts and `organizerFollows`; the `hostOrganizerOwnerViews`
projection keeps the last 40 of them with the editable content. A signed-out visitor sees one quiet sign-in
line above the footer (today's claim sign-in); a signed-in visitor who is not
on the team sees only the public page. Photo uploads and removals, events and
live tools stay in Catch Host.

Edits reach the public page within a minute without a purge: an organiser
write rebuilds `organizerPublicPages` through the `publicPages` projection of
`dispatchOrganizers` within seconds, a server render reads the rebuilt record,
and the CDN's cached HTML expires after `s-maxage=60`. The owner view re-reads its own data after
every write, so the team sees the change at once.

## Current State

The website is already split out of the old monolithic shell:

- `website/src/app/next/PublicPage.tsx` and `PlaybookPublicPage.tsx` choose and
  draw the public pages, and `website/src/app/next/PrivatePage.tsx` the
  [private ones](#private-pages), each with its page-level lifecycle hooks and
  its own lazily loaded code.
- `website/src/app/routeRegistry.ts` owns runtime route patterns.
- `website/src/features/eventRehearsal/` owns the no-login
  `/rehearse/:publicRehearsalId` synthetic guest phone. TanStack Query redeems
  and persists one deterministic browser slot, polls the Host virtual clock,
  caches returned guest mutations, and slows its cadence under the explicit
  low-bandwidth fault. `EventRehearsalPreview` is the provider-free Storybook
  and unit-test seam; it composes shared Event Runtime primitives with a
  persistent practice banner, bounded guest actions, fault notices, and a
  read-only completion state. Auth, OTP, production registration and private
  Host data are deliberately absent.
- `website/src/content/meta.json`, validated by
  `website/src/content/meta.schema.json` and
  the browser-safe `website/src/content/metaContract.ts`, owns static page
  metadata and the static labels used for generated organizer and event HTML.
  `website/src/app/pageMeta.ts` runtime-validates on client module load;
  `tool/marketing/website_meta_contract.mjs` adds filesystem reading for Node
  tools. Ajv parity tests run valid and invalid fixtures through both the
  JSON Schema and browser validator. Neither consumer owns a duplicate validator
  or copy of the strings.
- An address no page owns answers HTTP 404 from the site itself
  (`website/proxy.ts`), and every release is probed for one before it goes live
  (`website/scripts/next/deployedSmoke.mjs`).
- `design/website/routes.json` records the public route contract, review
  states, and Storybook/manual state coverage.
- `design/website/components.json` records route and section ownership, CSS
  ownership, and Storybook coverage status. It is validated bidirectionally
  against referenced Storybook `parameters.catchComponent` declarations by
  `tool/marketing/check_website_components.mjs`.
- Shared product outcomes may target a cross-runtime identity such as
  `feature.explore` or `feature.organizer_detail`; route metadata, static output,
  React components, actions, and evidence remain owned by the website runtime.
  Organizer Search is the first live projection: the feature compiler resolves
  its three real route states, controller actions, route/section Storybook
  previews, focused controller tests, and public listing projection schema into
  the same generated `feature.explore` artifact as Flutter Explore. The removed
  `saved-organizers` route state belongs to organizer detail storage and was not
  an Organizer Search state.
- All stateful marketing route authorities are now compiled. Marketing Home
  owns public discovery handoffs, store availability, Host routing, and member
  waitlist conversion. Host Acquisition owns the standalone-tooling narrative,
  external-booking setup walkthrough, live-module catalog, explicit
  current-versus-coming-later boundary, and the five-stage beta application.
  Organizer Claim binds both the
  canonical workspace and dynamic lookup route so known, not-found, pending,
  already-claimed, and unavailable authority states remain exact. Privacy,
  Terms, Help, and 404 stay explicitly excluded as static/fallback surfaces;
  the legacy organizer-listing route stays grouped because its difference is
  static canonical/noindex policy rather than an independent workflow.
- Marketing mutations use the frozen-snapshot variant of
  `ARCH-PENDING-SNAPSHOT-001`. Waitlist, Host application, canonical Claim,
  and listing Claim register one active request, disable their complete native
  form boundary, guard controller entry points against same-tick duplicates,
  and temporarily block sibling forms, shared route links, and browser exit.
  This keeps the visible draft, auth session, step, and submitted payload
  identical until the request settles.
- Marketing Home and Host Acquisition bind their remote lead mutation to the
  shared `contracts/http/join_waitlist_request.schema.json` and
  `join_waitlist_response.schema.json` contracts. The generator projects the
  same types into website and Functions code, while both boundaries reject
  malformed payloads and responses.
- `website/src/generated/hostListings.json` is production-only and excludes
  `dataOrigin: "catchDemo"` plus Firestore organizer records that do not
  resolve to a `live` city in the active market pack. Legacy scraped seed
  directories and their CLI inputs are retired; production materialization
  reads canonical `organizers/{id}` documents only. Multi-market organizer
  listings expose only their live-market projection in production. Storybook reads the explicit demo-inclusive
  `hostListings.demo.json` projection through `stories/fixtures/hostListings.ts`.
  The production read-only snapshot stage regenerates `hostListings.json` from
  canonical Firestore organizer documents and passes only the validated listing
  outputs to the uncredentialed exact build; promotion never rematerializes
  them. The committed JSON is a static build projection, never the operational
  source of truth. The pretypecheck gate validates both outputs.
- Public event pages are the acquisition boundary for standalone Host events.
  A capability-eligible event may offer phone-OTP RSVP/waitlist without asking
  for Consumer dating-profile setup. The mutation is server-owned, links or
  creates an `eventAttendees` record with `webOtp` source, and returns only the
  attendee's event-scoped state. The website never reads a private roster or
  writes `eventBookings` directly. A first registration may seed a private
  onboarding draft with the attendee-supplied name and verified phone for an
  intentional later Consumer onboarding continuation; this does not create a
  profile. Optional organizer WhatsApp and SMS permissions are independent,
  unchecked by default, and organizer-scoped. Event registration, imported
  contact data, and account prefill do not grant either channel or Catch
  advertising permission. Catch ticketing and profile-dependent
  Consumer features remain separately gated capabilities. The read-only
  production materializer publishes only explicitly OTP-enabled events and
  obtains capacity totals through Firestore `count()` aggregation; it never
  downloads attendee rows or contact fields into the website build.
- Public Forms at `/f/:publicFormId/` are a standalone respondent product
  surface rather than a marketing conversion form. The route lazy-loads its
  controller and governed primitives, resolves only a server-sanitized active
  version, and supports version-bound autosave, explicit review, submission
  receipts, withdrawal, source-link attribution, and iframe presentation.
  Identity policy can require verified phone, email magic link, or a Catch
  account without requiring Consumer app installation. File and signature
  controls stay unavailable until their secure upload and consent tranche is
  complete; the UI does not pretend that placeholder inputs are functional.
- Organizer website URLs come from the canonical document's
  `publicPage.canonicalPath`; the Firestore `organizers/{organizerId}` auto-id
  is an internal identity and is not a URL convention. Route reservations make
  slugs unique independently of document creation.
- Organizer listings consume the canonical `supplyCapabilities` projection.
  Unclaimed supply never renders Catch booking, payment, waitlist, or direct
  host-contact actions; it remains claimable, and review eligibility begins
  only after an event ends. Missing or invalid capabilities fail closed. The
  generated static projection derives legacy records conservatively while the
  production backfill completes, but React does not re-infer policy from
  provenance or claim copy.
- `design/public_surface_behavior.json` is the cross-surface authority and
  action matrix described by
  `docs/web_surface_architecture.md#public-viewer-and-listing-authority-matrix`.
  Website listing policy must consume canonical ownership, claim,
  verification, publication, independent claim/review-target/read/write
  capability fields, and runtime availability; it must not infer an enabled
  action from provenance or sign-in state. Published-but-suppressed records and
  review capabilities without a verified canonical target fail closed. The
  strict checker plus
  `website/src/features/organizers/ui/publicSurfaceBehavior.test.ts` prove every
  registered website row against production policy and presentation adapters.
- Home event discovery applies the pure `homeEventEligibility.ts` selector:
  only future Catch events in market-pack live cities are eligible. External
  events remain listing-page evidence, and city aliases normalize at this
  boundary. The selector receives `now` explicitly and has focused tests.
- `tool/marketing/check_website_routes.mjs` validates route URL, metadata,
  static output, generated listing coverage, and referenced Storybook
  `parameters.catchRoute` declarations.
- `tool/web/check_react_ui.mjs` runs the shared ESLint UI preset. Production
  raw markup and drawing props remain exact shrink-only debt until migrated
  into `@catch/web-ui`; story/test controls retain shared-owner boundaries.
- `tool/web/check_react_component_governance.mjs` prevents React app/feature
  code from hand-rolling governed component families. Its `--families-json`
  output is generated on demand and documents the known-family blocklist
  limitation; it is not a checked-in reader snapshot.
- Website buttons, fields, checkboxes, choice chips and grids, choice cards,
  empty states, status badges and data tables adapt the `@catch/web-ui` native
  controls; each adapter's entry in `design/website/components.json` names its
  contract with `componentId`. Visual classes, authored labels, domain variants
  and feature composition stay website-owned until Phase 7e ships the styled
  components. The `web:shared-ui-adoption` inventory gate requires that
  decision for every shared export matching a registered contract.
- Shared route/page shell presentation lives in `website/src/shared/site` as
  `PageShell` and `WebsitePageMain`. The page choosers in
  `website/src/app/next/` own lifecycle hooks and page selection, but
  configure `PageShell` instead of rendering raw `page-shell` markup. Ordinary
  route files use `WebsitePageMain`; routes with their own visual shell keep
  using shared route-specific mains such as `ClaimFlowMain`. Raw `page-shell`
  wrappers and raw `<main>` tags are
  blocked by `web:react-component-governance`.
- `website/src/features/host/ui/HostPage.tsx` is the single canonical host route.
  `/host/preview{,/**}` is retired at Firebase Hosting with a permanent redirect
  to `/host/`. `HostPage.tsx` composes the board's bands itself. `/host/apply/` retired
  (12 Nov 2026) with a permanent redirect to `/host/#start`: Catch Host is a
  free trial that starts in the app. The pre-#704 host sections
  were retired in CAT-218; Linear CAT-224 records their copy. The public route starts with an external guest
  list and a no-download attendee runtime; Catch-native booking, member
  profiles, chats, and network effects stay below the explicit coming-later
  boundary.
- The listing-strength heuristic remains available only for internal
  ordering; public organizer cards, directory results, and listing diagnostics
  must not render it as a percentage or quality score.
- `website/src/features/home/ui/HomePage.tsx` is now a thin home route shell.
  Visible Home route sections live in
  `website/src/features/home/ui/sections/homeSections.tsx`, with route and
  section Storybook coverage registered in `design/website/components.json`.
- The analytics consent banner is `CatchConsentBanner` from `@catch/web-ui`.
  `website/src/features/marketing/ui/MarketingConsentBanner.tsx` owns consent
  state, copy and analytics choices and passes them to the banner. On a phone
  it is one short line over Allow, Reject and Customize in a row, with the full
  statement under Customize; the choices stored are the same at every width.
- A playbook page turns on the phone bar with `footer.phoneBar`
  (`features/playbook/ui/PlaybookPhoneBar.tsx`): the product, organizer-type and
  pricing pages do. It names the founding days only while the visitor's own city
  has places, hides while the page's own start button is on screen, and, like
  every `CatchSiteDock`, gives way to the consent banner while that is open.
- On a guest page the same flag draws `features/marketing/ui/GuestPhoneBar.tsx`
  instead (See plans and WhatsApp), as the not-found page does; it hides while
  the page's own button to the plans is on screen.
- WhatsApp links in a host page's menu, footer and phone bar type the page's
  topic, from `hostQuestionMessageFor` in `website/src/content/site.ts`.
- App-download CTAs and store buttons were retired in CAT-218 (Linear
  CAT-224). `web:react-component-governance` still blocks raw
  `app-download-ctas` and `store-button` markup, so a rebuild goes through
  `@catch/web-ui`.
- The consumer waitlist form was retired in CAT-218 (Linear CAT-224). The
  `joinWaitlist` contract and `/api/join-waitlist` route stay, because the
  host application flow submits through them.
- Organizer search is part of Explore: `/organizers/` redirects there (CAT-261).
- `contracts/catalogs/public_page_layout.json` sets the sections of the
  organizer and event pages, their order and their headings, for the website
  and the app. `tool/contracts/generate_public_page_layout.mjs` writes
  `website/src/shared/pages/generated/publicPageLayout.ts` and
  `packages/catch_pages/lib/public_page_layout.dart` from it. To move, add or
  rename a section, edit the catalog; both pages map every section to a node,
  so a missing one fails to compile. Each fact has one place on a page, and
  the tests of both surfaces fail when one shows twice, except the
  venue, which the website's Getting there says again beside its map link.
- An event page and an organizer page link their own city's pages in the header
  and footer: `website/src/server/cityLinks.ts` reads that city's one
  `cityPlans` document, and a failed read keeps the links every page has.
- `website/src/features/organizers/ui/HostListingPage.tsx` renders the organizer
  page, a link-in-bio page rebuilt in CAT-251 from the `organizerPublicPage`
  read model. `organizerPage.ts` turns the read model (or, without one, the
  listing) into an `OrganizerPageRecord`, and `organizerPageView.ts` derives
  what the page shows at the read time.
  `useOrganizerPageController.ts` owns the viewer role, follow, share and QR,
  the hidden follow-by-phone and review seams, and the organiser analytics for
  link, event and claim clicks.
  `sections/HostListingSections.tsx` arranges the sections in
  `sections/organizerPage/` in the shared order: the identity, then on a
  `CatchSplit` the next event and links in the rail, and more dates, photos,
  reviews, about, the claim block and credits beside it.
  Every visual part is a `@catch/web-ui` component (D18); the sections bind
  data and copy only.
- An unclaimed listing (read-model claim state `unclaimed` or `claimPending`)
  says so wherever it shows: once at the top of the organizer page, with Claim
  and Report or remove beside it, the claim block at its foot, and the
  short label and Report link on discovery organizer cards (listings plan B4,
  issue 2162). Every report link is `listingRequestHref` in
  `website/src/content/listingRequest.ts`, so the form prefills the organiser.
  All of that wording is `unclaimedListingCopy` in
  `website/src/content/organizerPage.ts`, the one place counsel edits it.
  Claimed and verified organisers show none of it.
- Organizer and event pages render reviews with one row,
  `website/src/features/reviews/ui/PublicPageReviewRow.tsx`, including the
  organizer's reply. `CatchReviewItem` is the home page's quote card. The old listing review
  shells (`ReviewSignalLane`, `ReviewSignalCard` and the `ListingReview*`
  wrappers) were retired with those pages (CAT-251, CAT-252).
- The claim flow is drawn from `@catch/web-ui` on the RbWebClaim boards
  (P4.4): `ClaimPageSections.tsx`, `InstantClaimSection.tsx` and the shared
  claim parts in `ClaimParts.tsx` (`ClaimHead`, `ClaimPageCard`, `ClaimSteps`,
  `ClaimGuidance`, `SplitOnly`/`UnsplitOnly`). The demo continuation
  (`?continuation=`) is drawn the same way in `DemoContinuationWorkspace.tsx`.
- `website/src/features/claims/ui/ClaimPage.tsx` now keeps route shell and
  controller selection only. Claim URL parsing lives in
  `website/src/features/claims/model/claimRouting.ts` and is injected from
  `website/src/app/next/PublicPage.tsx`; the claim controller must not read
  `window.location` or import organizer routing helpers. Claim hero,
  URL-state panels, and form workspace rendering live in
  `website/src/features/claims/ui/sections/ClaimPageSections.tsx`, with route and
  section Storybook coverage registered in `design/website/components.json`.
- `website/src/shared/site/**` owns neutral site shell/display primitives:
  the public chrome in `PublicSiteChrome.tsx` and `SectionHeader`.
- The website draws every visual part from `@catch/web-ui`
  (`packages/web-ui`). It has no local UI kit (`website/src/shared/ui` was
  deleted in #1466) and no page stylesheets: `PageShell` places each page on
  the day `CatchRoot`, and the entry points import only
  `packages/web-config/styles/catch-web.css`. A part the website needs that
  web-ui lacks is added to web-ui as a registered component with its story.
  Neutral site chrome composed from web-ui lives in `website/src/shared/site/**`;
  domain adapters live in their owning feature folder.
- `website/.storybook/**`, `website/src/stories/MarketingRoutes.stories.tsx`,
  `website/src/stories/HostSections.stories.tsx`,
  `website/src/stories/ClaimSections.stories.tsx`, and
  `website/src/stories/OrganizerPage.stories.tsx` provide the first
  component-first workbench for route-linked and section-linked review.
- Website CSS ceilings come from the merge base (`screens.web_page_css_lines`),
  and the merge base has none, so a new website stylesheet fails the gate.
- TanStack Query is installed in both React apps. `website/src/shared/query/**`
  and `admin/src/shared/query/**` own query providers and query-key factories.
  Admin Data Quality is the first admin reference migration from manual loading
  state to `useQuery`; Admin Role Management now uses query keys for assignment
  reads and exact-uid role loads, with exact-user pending state derived from
  query fetching plus an explicit save mutation and assignment cache
  invalidation. User Analytics report reads now use payload-scoped query
  keys while lookup inputs, range controls, and the active report handoff remain
  controller-owned. Marketing Ops bridge loading now uses a shared query key and
  updates that cache after draft creation and local review decisions; review and
  draft-create pending rows are derived from TanStack mutation state. Event
  Intake dashboard bridge loading now uses the same query-cache pattern while
  review decisions and local source/candidate edits update the bridge cache;
  review-decision pending rows are derived from TanStack mutation state.
  Organizer Intake decision, curation, event-candidate, policy-gap, and
  location-resolution pending rows are also derived from named mutation keys
  instead of local in-flight maps.
  Finance Ops overview loading now uses the finance query key while issue
  filters and selected issue state remain local to the controller. Growth KPI
  snapshot loading now uses range-scoped query keys while stage/search filters
  and selected signal state remain local to the controller. Overview dashboard
  loading now uses separate overview and analytics query keys keyed by mode,
  role access, and analytics payload while filter form state remains
  controller-local. Safety Triage queue and detail reads now use explicit query
  keys while filters, selection, review notes, assignment notes, and recent
  session receipts remain local to the controller. Event Publishing canonical
  list, external supply list, and selected-detail reads now
  use explicit query keys while query inputs, filters, active view, selected
  external row, and edited event form state remain local to the controller.
  Listing public reviews are the first website reference migration for remote
  reads, mutations, cache updates, and invalidation. Claim request submission,
  waitlist submission, and host application submission follow the same website
  mutation convention and frozen-snapshot pending boundary. TanStack mutation
  state drives the visible disabled boundary; a synchronous controller ref
  prevents a duplicate before React can publish that state.
- Feature folders exist under `website/src/features/**`.
- `website/src/features/events/**` owns the generated event-detail route,
  event projection normalization, and event-scoped review filtering. It
  composes organizer authority and event-scoped review presentation with the
  existing guest entry controller. The shared invitation primitives place event
  artwork beside identity, host and essential facts on desktop, and stack them
  with one persistent guest action on mobile. The inline and mobile actions
  consume the same account-scoped server state. Phone verification and booking
  retain their existing controllers inside an accessible dialog; polling never
  replaces an active transaction controller. Optional description, itinerary,
  requirements, accessibility and reviews are omitted when absent. Artwork comes
  from the published event, with a typographic fallback; the illustrated dinner
  poster is a synthetic Storybook fixture only. The public display contract
  references canonical event media, meeting-location and itinerary definitions;
  generated browser schemas validate those optional projections. The route
  loads bounded published reviews for the resolved organiser/event only (50 per
  query), preserving moderation, anonymity and review capability checks. Failures
  render an unavailable state, never a zero-review claim. Upcoming events use
  explicitly labelled organiser feedback; completed events prefer their own
  reviews. Public rating counts distinguish verified attendance from followers.
  Age requirements come from canonical constraints; admission, waitlist and
  cancellation labels come from event policy. Optional host-authored guest notes
  are read only from `eventFormat.activityDetails.publicDetails` (requirements,
  accessibility, included; nonblank strings up to 2000 characters each). This
  existing extension namespace is opt-in public content; other activity details
  never enter the DTO. Host creation, saved drafts, repeat prefills,
  published-event editing and private setup expose accessibility and inclusion notes through this namespace.
  Clearing either note removes it without replacing sibling format settings;
  absent notes stay absent. Requirements remain available to existing producers.
  Public location/address and itinerary duration are rendered without inventing missing values. Registration context is separate
  from the account controller: restricted web registration is not a closed event,
  and closed events retain booking recovery. The route
  retains authorized `/join/` entry rather than recreating the live runtime;
  shared Catch tokens own its type, color, spacing, radius, and activity accent.
- The public header is the system's site top bar (`CatchTopBar variant="site"`)
  through `PublicSiteHeader`; under 600px its links move into a `CatchMenu`.
  Its labels come from `content/site.ts`, which only `PublicSiteChrome.tsx`
  may read, so shared chrome never imports route-specific content.

The next refactor should focus on page decomposition, not another top-level
framework rewrite. The largest current files are page assembly points:

| File | Current role | Refactor pressure |
|---|---|---|
| `website/src/features/home/ui/HomePage.tsx` | Thin home route shell that wires site chrome to `consumerHomeSections` | Keep route assembly here; move future Home section edits into `features/home/sections/` and promote repeated visual parts to `@catch/web-ui`. |
| `website/src/features/organizers/ui/HostListingPage.tsx` | Thin organiser page shell that wires `useOrganizerPageController` to `HostListingSections`, between the site header and footer (`PublicSiteHeader`, `PublicSiteFooter`) on every organiser page | Keep page sections under `features/organizers/sections/organizerPage/`; new visual parts go into `@catch/web-ui`, not feature code. |
| `website/src/features/host/ui/HostPage.tsx` | Canonical host assembly with core, supporting, and Playbook section imports | Keep the route file as a table of contents; section bodies stay under `features/host/sections/`. |
| `website/src/features/claims/ui/ClaimPage.tsx` | Thin claim route shell using injected `ClaimRouteState`, `useClaimFlowController`, and `ClaimPageSections` | Keep route URL parsing in `features/claims/model/claimRouting.ts` and `app/next/PublicPage.tsx`; keep auth/submission behavior in the controller; keep visible route sections in `features/claims/sections/`. |

## Architecture Rules

1. Route-first before component-first.

   Public route behavior starts in `design/website/routes.json`. Any route,
   metadata, robots, sitemap, generated listing, or static-output change must
   update that contract and pass:

   ```sh
   node tool/run.mjs check marketing:website-routes
   ```

   Route stories with `review.stateCoverage.storybook` must declare matching
   `parameters.catchRoute.id`, `reviewStates`, and `stateCoverage` entries.
   Manual-only route states stay in `stateCoverage.manual`; do not mark a route
   `ready` unless it has at least one Storybook-backed state.

   Static metadata is read from `website/src/content/meta.json` through its
   validated contract. `website/src/server/routeContract.test.ts` asks the live
   site's own code about every page in the register, and about the sitemap.

2. Marketing-authored copy belongs to the content layer.

   `web:website-copy-ownership` scans production `.ts` and `.tsx` and blocks
   new visible JSX text (including single-word labels), accessibility copy,
   copy-bearing prop/data literals, and validation/status messages outside
   `website/src/content/**`. Copy belongs in direct page-specific content
   imports; permanent technical exceptions belong in the reasoned allowlist.
   The gate fails on any string outside it, and rejects malformed, duplicate or
   stale allowlist entries, so an exception cannot survive without a live
   finding.

   ```sh
   node tool/run.mjs check web:website-copy-ownership
   ```

   Templates use `content/interpolate.ts`. Its runtime contract rejects
   missing, extra, and misspelled tokens and is shared by the site and
   the Node checks. Literal templates infer exact token keys at
   compile time; `interpolate.typecheck.ts` proves missing and extra keys fail.
   Copy-bearing template expressions are included in the ownership ratchet.

3. Component ownership follows the route contract.

   Component review starts from `design/website/components.json`. Route and
   section stories must attach `parameters.catchComponent.id`, `routeIds`, and
   `states` to registered component coverage, and any component marked
   Storybook-ready must pass:

   ```sh
   node tool/run.mjs check marketing:website-components
   ```

   Keep component entries route-linked through `routeIds`; do not create a
   parallel component inventory that cannot be traced back to public route
   review. The checker validates both directions: ready registry entries must
   point to matching story exports, and referenced stories must point back to
   known ready component ids, valid route ids, and registered state names.

   Storybook stories that render query-backed sections must wrap those sections
   in `WebsiteQueryProvider` so the workbench matches the runtime root. The
   global Storybook preview now provides that runtime boundary for every story.

   Accessibility runs through the Storybook Vitest addon in Playwright
   Chromium with axe failures blocking. The pretypecheck scanner
   (`npm run check:storybook-a11y`) refuses a story that turns the check down.

4. The app shell resolves routes and lifecycle only.

   `App` should choose the route, metadata, page class, page-level captures, and
   shell lifecycle hooks. It should not own page content, feature state, form
   mutation logic, analytics payload assembly, or generated-listing selectors.

5. Page components compose sections; controllers own state.

   Page files should mostly assemble feature sections. Hooks/controllers own URL
   state, forms, local persistence, Firebase calls, analytics side effects, and
   mutation status.

6. Feature folders own domain-specific UI.

   Do not promote a component to shared UI because it is visually reusable once.
   Shared UI is for neutral primitives with stable semantics across multiple
   features. Domain blocks such as listing diagnostics, host product sections,
   claim proof panels, and review lanes stay feature-owned until reuse is real.

7. Interactive controls go through shared primitives.

   Production drawing belongs in `@catch/web-ui`; existing raw markup is
   shrink-only debt. New controls compose existing library components.
   Missing component families follow the D17 decision path. Story/test
   controls retain their shared-owner boundary. Inline allow markers do not
   bypass the preset. The gate is:

   ```sh
   node tool/run.mjs check web:react-ui-lint
   ```

8. Governed component families and class names go through shared primitives.

   Website and admin code must not hand-roll governed component shells in
   feature, app, or Storybook code. Feature code also must not pass `className`
   directly; class ownership belongs in `@catch/web-ui` CSS modules or, for
   admin, `admin/src/shared/ui`. The class-name gate is:

   ```sh
   node tool/run.mjs check web:react-ui-lint
   ```

   The canonical governed-family list is printed on demand by
   `node tool/web/check_react_component_governance.mjs --families-json`. This is a
   known-family blocklist: passing the scanner does not classify novel shell
   families automatically, so repeated new shell drift must become a scanner
   family before handoff. The gate is:

   ```sh
   node tool/run.mjs check web:react-component-governance
   ```

   Exported website feature components are also governed. Any uppercase
   component exported from `website/src/features/**/*.tsx` must be declared in
   `design/website/components.json` as a route, section, flow, or supporting
   component, or made private. The component registry gate is:

   ```sh
   node tool/run.mjs check marketing:website-components
   ```

9. Generated data remains explicit.

   `website/src/generated/hostListings.json` is a generated projection. Feature
   code should read it through `features/organizers/model/data.ts` and typed selectors,
   not directly from pages outside the organizer feature.

10. Metadata and the route contract stay coupled.

   Metadata in `pageMeta.ts` and route resolution in `server/publicRoute.ts` must
   stay covered by the route contract. Legacy organizer routes must preserve
   canonical/noindex behavior before and after hydration.

    Website analytics payloads are also version-coupled to the copy migration:
    `trackMarketingEvent` appends the immutable `website_copy_v2` content
    version, and the pretypecheck analytics contract covers page events plus
    unset, essential-only, and accepted consent presentation states. Both CTA
    wrappers use the same tested `marketingCtaClickParameters` builder, keeping
    the existing `cta_label`/`cta_href` transport exact.

11. Analytics and Firebase boundaries stay centralized.

   Consent, event IDs, attribution, GTM/dataLayer emission, and organizer
   analytics dispatch should go through shared analytics services. Feature
   controllers may decide when a business event happened, but should not
   duplicate low-level analytics mechanics.

12. CSS ownership follows component ownership.

   Global CSS defines tokens, resets, shell utilities, and shared primitives.
   Feature CSS belongs beside feature concepts, even if it remains imported from
   a central stylesheet during the migration. Avoid adding unrelated rules to
   broad compatibility files such as `responsive.css`.

## React Dependency Decisions

The React apps should use maintained ecosystem primitives for routing and
server state instead of growing custom pathname, query-string, loading, retry,
and mutation machinery.

| Need | Flutter app analogue | React decision | Scope |
|---|---|---|---|
| URL routing, dynamic path params, search params, links, back/forward behavior | `go_router` | Add `react-router` | `website/` and `admin/` |
| Firebase/server reads, callable mutations, cache invalidation, loading/error states, retry/dedupe | Riverpod async providers and repositories | Add `@tanstack/react-query` | `website/` and `admin/` |
| Cross-feature client-only state | Riverpod client state providers | Keep local React state, `useReducer`, and narrow context first | Add a store only when a real shared client state appears |
| Long form state and validation | Form models plus generated validation contracts | Defer form library selection | Re-evaluate when refactoring host application, claim flow, or admin intake forms |

### Router Direction

Use React Router as the default router for both React apps.

- In `website/`, Next's server chooses the page (`website/src/server/publicRoute.ts`,
  or `website/src/app/privatePages.ts` for a private address). React Router only
  gives that page its location and path values, from the route patterns in
  `website/src/app/routeRegistry.ts`. It must not replace
  `design/website/routes.json`, or the route-contract checks; those remain the SEO/deploy source of truth. Organizer-directory
  search/filter URL state is router-owned through `useSearchParams`, not manual
  `window.history` or `popstate` listeners. Claim lookup URL state is parsed by
  `features/claims/model/claimRouting.ts` from React Router location/params and passed
  into `ClaimPage`/`useClaimFlowController` as `ClaimRouteState`; claim
  controllers must not default to global browser location.
- In `admin/`, React Router should replace `activeNav` as the primary section
  source of truth. Admin screens should be URL-addressable, refresh-safe, and
  compatible with lazy route modules and role guards.
- Prefer React Router before TanStack Router for the first migration because the
  current need is route ownership and URL correctness, not a fully typed router
  framework. Revisit TanStack Router only if search-param-heavy workflows become
  central enough that typed, validated search state is worth a larger routing
  stack decision.

### Server-State Direction

Use TanStack Query as the default async/server-state layer for both React apps.

- Providers are wired at both React roots. Query-key factories live under
  `shared/query/queryKeys.ts` in each app.
- `admin/src/features/system/controllers/useSystemController.ts` is a good
  reference: it uses `useQuery` per source, so one failed read leaves the others
  on screen, and keeps UI-local filters and selection in React state.
- In `admin/`, start with the repeated controller pattern: `useEffect`,
  `isLoading`, `error`, manual refresh, callable invocation, and post-mutation
  reloads. Convert one small controller first, then reuse the query-key and
  mutation conventions.
- In `website/`, keep generated/static data as plain imported data. Use TanStack
  Query only for real async boundaries such as claim lookup/submission, review
  submission, waitlist/host form mutations, and remote manifests or callable
  reads.
- Query keys should live with the feature or shared API client that owns the
  remote contract. Mutation invalidation should name the affected query keys
  explicitly.
- Claim request mutations use `websiteQueryKeys.claims.request`, then
  invalidate `websiteQueryKeys.claims.lookup` and
  `websiteQueryKeys.claims.requests` after successful submission.

### Store And Form Libraries

Do not add Redux, Zustand, Jotai, or another general client-state store in the
first pass. After React Router owns URL state and TanStack Query owns server
state, the remaining state in these apps is mostly view-local UI state that
React state, reducers, and narrow contexts can handle.

Do not add React Hook Form in the first pass. It is a plausible later tool for
the host application, claim proof, and admin intake forms, but the current
brittleness is routing and async server state. Pick a form library only during a
specific form refactor, with validation tied back to existing data contracts.

## Feature Structure

The website and Admin share one layout, and `node tool/run.mjs check
web:feature-layout` keeps it: a feature's files sit in folders that say what
they do, and nothing else sits in the feature's own folder.

```text
src/features/<area>/
  api/          calls to the server
  controllers/  hooks that hold a flow's state
  model/        plain data, rules and selectors
  ui/           pages and components
```

### Import Boundaries

- `app/**` may import feature pages, validated content, route metadata,
  lifecycle hooks, analytics, and generated route contracts.
- `content/**` contains authored data and browser-safe pure contract helpers;
  it may import only other content modules and must not contain JSX or read
  `import.meta.env`. The import-boundary scanner enforces those source rules.
  Route features may read their page-specific content directly; do not add a
  global content barrel that pulls unrelated route copy into lazy chunks.
- `content/site.ts` owns site-wide authored labels such as app-store CTA copy.
  The feature hook owns `import.meta.env` reads and joins destinations to copy;
  environment access never belongs in the content layer.
- `content/legal.json` owns the published `/privacy/`, `/terms/`, and `/help/`
  content plus confirmed operator and grievance facts; `content/legal.ts`
  exposes its typed runtime contract. `content/site.ts` owns the public contact
  destination and site-wide legal footer links. A pretypecheck contract rejects
  placeholders, incomplete sections, or missing route registration.
  Native apps link to these routes from consumer Settings and the Catch Host
  account menu. Both stay fail-closed: an entry renders only when
  `CATCH_PRIVACY_POLICY_URL`, `CATCH_TERMS_URL`, or `CATCH_HELP_URL` holds a
  valid https destination. Every `tool/env/dart_defines/*.json` file sets the
  same canonical trailing-slash routes; `packages/platform/test/legal_links_test.dart` and
  `tool/validate_firebase_environment.sh` reject missing, non-https, or aliased
  values. Privacy and Terms are separate documents and must never alias the
  same route.
- `content/markets/index.ts` selects the active market pack. City lists,
  currency, geo-adaptive labels, India-specific comparison columns, and example
  event name/venue/city/currency belong in that pack rather than page or
  shared-UI modules. Host create-flow fixtures and application defaults read
  those values through `@content/markets`.
- Market cities come from `contracts/catalogs/markets.json` through the
  generated `content/markets/generated/catalog.ts`: catalog id, slug, aliases,
  retired `legacySlugs` (redirected), IANA timezone, and lifecycle `status`. Country/store availability, locale, ISO currency,
  and featured city are pack-level contracts; event-live and form options are
  derived from the city records rather than parallel city lists.
  `check:market-pack` validates references and formatting; Home eligibility
  resolves generated listing labels/aliases back to city ids.
- Feature pages may import their own feature modules, `shared/**`, and explicitly
  named cross-feature controllers only when the product flow requires it.
- `features/claims/**` may depend on organizer listing models because the claim
  flow selects an organizer.
- `features/events/**` may depend on organizer listing policy and models,
  review presentation, and marketing app-download adapters because event
  details inherit organizer authority while keeping registration source-aware.
- `features/organizers/**` may depend on claim and review controllers for the
  listing page, and on the event projection for event-card deep links and the
  executable public-surface behavior harness, until those panels move behind
  local adapter components.
- `shared/**` must not import from `features/**` or route-specific `content/**`.
- `generated/**` should be read through a typed feature-owned adapter.

## Recommended Refactor Order

1. Keep the route shell stable.

   The page choosers live in `website/src/app/next/` and route patterns in
   `website/src/app/routeRegistry.ts`. Preserve public output, canonical/noindex behavior,
   metadata, and lazy route chunks before moving deeper URL state
   or adding component-first review.

2. Keep the organiser page a table of contents.

   `HostListingPage` stays a thin shell. `useOrganizerPageController` owns
   follow, share, the hidden backend seams and analytics, and
   `HostListingSections` only arranges the sections in
   `sections/organizerPage/`, in the order
   `contracts/catalogs/public_page_layout.json` gives:

   - `OrganizerIdentitySection`
   - `OrganizerNextUpSection`
   - `OrganizerLinksSection`
   - `OrganizerEventsSection`
   - `OrganizerPhotosSection`
   - `OrganizerReviewsSection`
   - `OrganizerAboutSection`
   - `OrganizerClaimSection`
   - `OrganizerCreditsSection`

   Business logic stays in `organizerPageView.ts` and the controller, and each
   section keeps its component-registry and Storybook coverage.

3. Keep `HostPages` split.

   `/host/` lives in its route file (`HostPage.tsx`); `/host/apply/` retired
   to a redirect. Shared host sections live under `features/host/sections/`.
   No `HostPages` barrel remains; import the route files directly.

4. Keep shared site primitives split.

   The public chrome (`PublicSiteChrome.tsx`) and `SectionHeader` live in
   `shared/site`.
   Keep using direct `shared/site` imports for new page code. Do not turn
   one-off host/listing/product sections into shared primitives. Do not recreate
   the retired `website/src/components/site.tsx` barrel; import from the
   canonical shared or feature owner directly.

5. Keep styling in web-ui.

   The website has no stylesheets. Layout and type come from `@catch/web-ui`
   components and tokens; a missing part is added to web-ui with its CSS
   module, registry entry and story, never as website CSS.

6. Keep `ClaimPage` decomposed.

   `ClaimPage` owns only site chrome, `useClaimFlowController`, and the
   route-level branch between URL-state rendering and the interactive workspace.
   `PublicPage.tsx` reads the URL inputs, and `claimRouting.ts` owns the
   typed `ClaimRouteState` parser that the route shell passes into `ClaimPage`.
   The flow renders on the white ground in the reading layout and ends with
   `PublicPageFooter`; only the demo continuation still wraps its content in
   `ClaimFlowMain`. Do not render the raw `claim-flow` route shell or claim
   auth-row modifier in feature code. Keep visible rendering in
   `ClaimPageSections.tsx`:

   - `ClaimHeroSection`
   - `ClaimUrlStateSection`
   - `ClaimSearchSection`

   and the claim itself in `InstantClaimSection.tsx` (`InstantClaimPanel`):
   one phone sign-in, then a code from the listing's Instagram or Luma, with
   a staff review request (proof links and an optional note) as the fallback.
   Storybook section coverage should use mock controllers so auth and Firebase
   side effects stay out of the section workbench. `useClaimFlowController`
   owns finding the page; `useInstantClaimController` owns sign-in, the code
   checks, the review request and query invalidation.

7. Keep the component-first workbench route-linked.

   Storybook is the React equivalent to Widgetbook for the marketing website.
   Stories should use `design/website/routes.json` route ids and
   `design/website/components.json` component ids. `MarketingRoutes.stories.tsx`
   covers `/`, `/host/`, `/host/preview/`, `/claim/`, `/organizers/`, `/404/`,
   and the generated organizer listing family. Its `parameters.catchRoute`
   blocks are route-contract evidence, so keep `reviewStates` and
   `stateCoverage` synchronized with `routes.json`. `HostSections.stories.tsx`
   covers the shared host sections plus the Host Preview route section layer.
   `ClaimSections.stories.tsx` and `OrganizerPage.stories.tsx` cover the first claim/organizer
   section layers. Add
   route plus section stories before smaller reusable component atoms.

8. Keep server-state conventions explicit.

   TanStack Query providers and query-key factories now exist in both React
   apps. Continue with focused controller migrations: one query or mutation
   family at a time, with explicit invalidation after successful mutations.
   `Admin Data Quality`, `Organizer Publishing`, organizer intake mutations,
   public claims/reviews, website waitlist and host application submissions,
   `Access Review`, `Admin Role Management`, `User Analytics`, `Marketing Ops`,
   `Event Intake`, `Finance Ops`, `Growth KPI`, `Overview`, `Safety Triage`,
   and `Event Publishing` are the current reference adopters.
   `Access Review` keeps local
   form/filter/recent-decision state in the controller, but list/detail reads
   and the approve/deny mutation now use query keys, query state, and explicit
   invalidation. `Admin Role Management` keeps editable selected-role state in
   the controller while assignment reads, exact-uid role loads, exact-user
   pending state, and role-save invalidation go through TanStack Query. `User
   Analytics` keeps lookup/range
   form state local, but submitted report reads are cached by normalized payload
   so user id, preset/custom dates, and granularity do not collide. `Marketing
   Ops` keeps studio
   tab/composer/local-edit state local, while the bridge read and post-write
   bridge replacement use the shared query cache. `Event Intake` keeps
   tab/notes/local source and candidate edits in the controller, while the
   dashboard bridge read and review-decision cache updates use the shared query
   cache. `Finance Ops` keeps filter/selection state local, while finance
   signals are derived from the query-cached overview snapshot. `Growth KPI`
   keeps range, stage, search, and selection state local while overview and host
   analytics signals come from the range-scoped query snapshot. `Overview`
   keeps range, granularity, date, club, and event filters local while the
   overview snapshot and role-scoped host analytics payload use separate query
   keys. `Safety Triage` keeps queue/search filters, selection, decision notes,
   assignment notes, and recent session receipts local while the queue snapshot,
   selected detail, assignment mutation, and decision mutation use shared query
   keys and mutation pending state. `Event Publishing` keeps query inputs,
   filters, active view, selected external row, and edited event form state
   local while canonical list, external list, selected detail, save mutation,
   and external takedown mutation use shared query keys and mutation pending
   state. Organizer Intake, Event Intake, and Marketing Ops
   row-level pending state is derived from TanStack mutation state through named
   mutation keys. `web:react-query-state` fails on any manual
   loading/saving/submitting/in-flight state in feature controllers and feature
   `use*` hooks.

9. Keep React query-state enforcement active.

   Website and admin code now share `node tool/run.mjs check
   web:react-query-state`. The scanner is a plain gate over manual async state
   in feature controllers and feature `use*` hooks: any
   loading/saving/submitting/in-flight state fails, with no baseline.

10. Keep React primitive enforcement active.

   Website and admin share `node tool/run.mjs check web:react-ui-lint`.
   The ESLint preset owns production raw elements and JSX className/style
   props, and refuses every one; an inline disable or a suppression file fails
   too. Table/image families remain deferred under D17. The one scoped file is the server's preview-card image,
   which next/og draws to a PNG (`website/eslint.config.mjs`).

11. Keep React component-family enforcement active.

   The separate `node tool/run.mjs check web:react-component-governance` gate
   still owns governed component families. It prints its current family view
   with `--families-json`; no generated family snapshot is tracked. It remains
   a known-family blocklist, so add repeated new shell drift to that scanner.

12. Keep cross-surface primitive decisions classified.

   Run `node tool/run.mjs check web:shared-ui-adoption`. The tracker
   distinguishes adopted package semantics from deliberate surface-specific
   families; package exports, exact-name cross-app overlap, and adopted
   adapters cannot drift outside that decision record.

13. Keep a behavior test beside each controller.

   Run `node tool/run.mjs check web:react-controller-test-targets`: every
   marketing and admin feature controller/mutation hook needs a unit test that
   imports it, while aggregate coverage remains an informational report.

## Next Implementation Batch

The next code refactor should be small:

1. Add generated listing section states when new generated fixtures expose
   external events or event-evidence sections.
2. Move claim lookup reads to TanStack Query only if/when the lookup becomes a
   real remote read instead of generated-data URL resolution.
3. Migrate one more admin read or mutation controller with repeated manual
   loading state, using Admin Data Quality, Access Review, Admin Role
   Management, User Analytics, Marketing Ops, Event Intake, Finance Ops, Growth
   KPI, Overview, Safety Triage, and Event Publishing as references. Run a small
   inventory before choosing another admin async candidate so the next migration
   is driven by remaining manual load or mutation state rather than stale
   candidate prose.
4. Keep generated/static website data as plain imports; use TanStack Query only
   for true remote reads and mutations.

Run:

   ```sh
   node tool/run.mjs check marketing:website-routes
   node tool/run.mjs check marketing:website-components
   node tool/run.mjs check web:react-ui-lint
   node tool/run.mjs check web:react-component-governance
   node tool/run.mjs check web:react-query-state
   npm --workspace catch-marketing run typecheck
   npm --workspace catch-marketing run build:storybook
   npm --workspace catch-marketing run build
   ```

The next useful proof is applying the same convention to one additional admin
read or mutation family without changing the surrounding UI contracts.

## Public sitemap and conversion ownership

The consumer `/` is the Website v2 homepage (CAT-260): one city's plans from its
`cityPlans` read model, format tiles and chips that filter this week's plans, a
city picker that loads `/?city=<slug>`, organisers, the host band, the app band
and the FAQ. `content/homePage.ts` owns its copy; `useHomePageController` binds
the city's read model to the sections. `/explore/?city=…&format=…#events`
shows all matching events and retains app availability and the member
waitlist.

A launched city is open however few plans it has: it shows its honest count
("2 plans this week", or "New" before its first plan). A city that has not
launched shows the launching-soon state.

The header's `CityPicker` (`features/home/ui/sections/CityPicker.tsx`) serves the
homepage, Explore, the city pages and `/cities/`. One country with up to eight
cities opens a menu under the trigger; more countries open a sheet grouped by
country, which searches once there are more than eight cities. A country with
no city open says "Launching soon in {country}" once instead of marking each
city. The footer's Cities column lists the open cities with their notes, one
launching-soon line per country with none open, and "More cities →" to
`/cities/`, which lists every listed city by country: an open city links its
page, any other city the homepage launch notice (`/?city=<slug>#whats-on`).
Story fixtures with 2 and 25 cities (`stories/fixtures/homeCatalogs.ts`) keep
both layouts in the Storybook visual review.

### Founding places on host pages

`/host/`, `/pricing/`, the trial page and the organizer-type pages carry a strip
above the header: the free days a founding host gets in the visitor's city, how
many places are left there and "Claim a place"; the city's name opens the other
cities (`features/marketing/ui/FoundingPlacesStrip.tsx`). `/pricing/` also lists every
city (`FoundingPlacesBand`, the `foundingPlaces` custom section). A playbook page
asks for the strip with `"foundingPlaces": true` in its header.

The server reads the public counters and guesses the city while it renders
(`server/foundingPlaces.ts`), so the strip is in the first HTML, nothing moves
when the page wakes up, and no browser loads Firestore for it. Counts are at most
a minute old. These pages are never cached, because the strip depends on where
the visitor is; caching one means moving the city guess to the browser first.
No page's own words name a count: the strip and the table vanish once no city
has a place, or when the counters can't be read within 1.5 seconds.

### The trial page

`/host/start/` opens with `features/hostStart/ui/HostTrialStart.tsx` (the
`hostTrialStart` custom section). While a city has founding places its headline
is their free days, from the same counters as the strip. The store badges sit
right under it on phones, and a QR code that opens the band on the phone takes
their place from 840px. "Text me the link" follows, and the walkthrough is last.

Beside them, or under them on a phone behind one button, a host signs up in the
browser (`HostSignUp`): the phone code, then brand, city and format. It creates
the private page with `workspace.ensure`, offers Razorpay first
(`manageOrganizerFormPaymentConnection`, the Host app's own call), and saves a
first private draft with `event.plan`, or from a public event page with
`event.import-from-link`. `/host/events/review/` finishes and publishes the
draft. An account that already runs an organizer keeps it. A page whose only
event came from a link is still a try-it workspace, so it is removed 30 days
after its last use unless the host publishes or signs in to the Host app; the
last step says so. `model/hostStartClient.ts` is the only caller of these
commands here, and stories and tests replace it.

`content/hostWebApp.ts` is the one setting for the Host app in a browser: while
it is null, "Open in your browser", "Sign in" and every link into the Host app
stay hidden ([switching it on](release_operations.md#switch-on-the-host-app-in-a-browser)).

### Your organizer

`/host/home/` (`features/hostHome`) is where a signed-in host starts on the
web, after sign-up and from billing, agents and the owner view's settings. It
creates an event with the sign-up's form and links to the page that does each
other job: the organizer's page, a draft's review, billing, connected agents,
Razorpay and the Host app. It is a start page, not a dashboard: it keeps no
state or numbers of its own, and running an event stays in the Host app
([host product](host_product.md)). It reads the rows the Host app reads
(`watchHostedOrganizers`, `watchOrganizerDrafts`, `watchOrganizerComingEvents`),
and billing only for the owner.

### Money claims on host pages

"Ticket money goes straight to your own Razorpay account. We never hold it."
(`hostPricingLines.money`, on `/host/` and `/pricing/`; `content/legal.json`
says the same) is true of the *selected* payment route, not of every route the
code can run (`functions/src/platform/payments/paymentRoutes.ts`):

| Route | Whose account takes the payment | Claim |
|---|---|---|
| `razorpayOAuth` | The host's own Razorpay account | True |
| `nepalDirect`, `stripeConnectDirect` | The host's own account, another provider | We hold nothing, but it isn't Razorpay |
| `razorpayRoute`, `stripeConnectDestination` | Ours, which passes on the host's share | **False** |

The live app policy selected `razorpayOAuth` for tickets, form fees and
memberships, with no policy for India, when read on 31 Dec 2026, and Razorpay
Route is not pursued (#1125). A policy for one organizer can still differ.
Before selecting a platform-split route for anyone in India, change these lines
and the legal pages first.

The fee pages say GST is never added on top, in words that hold before and after
registration; `docs/release_operations.md` ("GST inside the cap") has the terms
change that must come before registering. The calculator's "You keep" takes off
a typical gateway fee (`typicalGateway` in `content/pricing.ts`): Razorpay's
published 2% plus 18% GST on that fee. Check it when Razorpay changes its prices.

`/host/` opens on the page-from-link tool (`features/tryIt`), drawn in the hero
with its own form words, so a pasted Instagram is read in place.

### Founder note

`/host/` and `/about/` carry a note from the founder (`FounderNote`, the
`founderNote` custom section). It draws nothing until `content/founder.ts` has
both their name and a photo under `website/public/assets/`, which they supply.
Never fill either with a stand-in.

### City guess and "Use my location"

The CDN keeps one homepage for everyone, so the HTML always shows the default
city. When the address names no city (`?city=`), the browser (`useHomeCity`)
asks `/api/home-catalog` for the city the visitor chose last (`?city=<slug>`)
or, with no choice, for a guess (`?guess=1`), and swaps that city's read model
in. The endpoint answers `private, no-store`. A named city always wins, and a
guess of "Other" or a city that cannot be read leaves the default in place.

The guess (`server/cityGuess.ts`) uses network location only. It tries the
nearest listed city to the network's coordinates within
`citySnapRadiusKm` (80 km, `content/markets/nearestCity.ts`, from the catalog's
latitude and longitude), then a listed city the network names (label or
alias), then the country's default city if the website lists it; anything else
is "Other". What reaches Cloud Run:

| Hop | Location headers |
|---|---|
| Cloudflare (proxied DNS) | `CF-IPCountry` always. `cf-ipcity`, `cf-region-code`, `cf-iplatitude` and `cf-iplongitude` from the "Add visitor location headers" managed transform, which the owner turned on in the dashboard and `tool/cloudflare/edge_policy.json` records under `declared`. |
| Firebase Hosting (Fastly) | Adds none. Whether it forwards Cloudflare's `cf-*` request headers to Cloud Run is not yet measured. |
| Cloud Run | Adds none; Next reads the request headers as forwarded. |

Until the Fastly hop is measured to forward the city and coordinate headers,
expect the guess to be country-level: an Indian visitor gets India's default
city, as before. The endpoint logs, once per server instance for each
distinct set, which location header names arrived and what the guess rested on
(`website_city_guess_headers`), never their values; that log is the measurement
for the Fastly hop.

"Use my location" in the picker calls the browser's Geolocation API only when
tapped, never on load. `features/home/model/locateCity.ts` snaps the position to the
nearest listed city in the browser and drops it; coordinates are never stored,
logged or sent. A city picked or found this way is remembered in
`localStorage` (`catch_city_choice_v1`, the slug and how it was reached:
`picked` or `precise`), which is essential storage for a choice the visitor
made, not consented measurement. The source (`CitySource`) is what the
waitlist contract's `citySource` records: the launching-soon "Tell me when it
opens" form sends the city's catalog `cityId` and `countryIsoCode`, and
`citySource` when the page knows how it reached the city, beside the label in
`city`, so `joinWaitlist` counts interest by city. The form also asks what the
person would come to (optional chips, none picked for them); `interests` is
stored only when they picked some, and Admin's Get notified page counts each
kind by city. The privacy page says what is
inferred. An unavailable catalogue does
not claim that a launched city is launching soon or has no events. Event cards use canonical detail URLs, public
publication policy and existing future-event eligibility. Illustrative fallback
photographs are labelled. Catch Experience explains active guest participation;
event badges and an Experience filter await an explicit eligibility field in
the public projection and must not be inferred from activity format.

The approved expanded host narrative remains a subsequent content increment;
this homepage change preserves the existing Host page and commercial terms.
Canonical organiser paths continue to come from `publicPage.canonicalPath`;
this consolidation does not rename organiser or event URLs.

`/host/` is the RbWebHostV2 board on the system; its retired-route anchors
(`#features`, `#use-cases`, `#how-it-works`, `#existing-tools`, `#pricing`) sit on
the bands that now carry that content (kinds of night, the night, layers,
pricing). Layers are not published commercial tiers. Catch Host is a free trial
that starts in the app from the landing's start band; `/host/apply/`, the
retired pilot intake, redirects permanently to `/host/#start`.

`/organizers/` owns real directory search; `/claim/` and `/claim/:listing`
own the existing claim flow on the standard site chrome (`PublicSiteHeader`,
`PublicSiteFooter`). Before a page is chosen, `/claim/` is the claim boards'
reading layout: one headline, the boxed `CatchSearchField`, the claimable pages
as one section of rows and a single "Start your free trial" tile for an
organiser who isn't listed, with how claiming works and its questions beside
it (`content/claimFlow.ts` `landing`, `content/claimGuidance.ts`).
Fictional listing rows and simulated console counters are removed, not mixed
into real discovery or offered as customer proof.

| Retired URL | Replacement |
|---|---|
| `/host/overview/` | `/` |
| `/host/platform/` | `/host/#features` |
| `/host/workflows/` | `/host/#how-it-works` |
| `/host/planners/`, `/host/mixers/`, `/host/clubs/` | `/host/#use-cases` |
| `/host/stack/` | `/host/#existing-tools` |
| `/host/directory/` | `/organizers/` |
| `/host/claim/` | `/claim/` |

These URLs have permanent Hosting redirects and client compatibility handling,
not duplicate pages. Query parameters survive; obsolete source anchors give
way to destination anchors. The Host compatibility handler repairs query strings
that Hosting appends after section fragments, before analytics or scrolling. `/host/#founding-hosts` still reaches the real
application through client compatibility. Postbuild clears stale retired HTML.
The old concept page, workflow-review page, prototype content/catalogs,
interactive simulators, parity fixture, forwarding shims and stories are deleted.
Git history preserves their provenance; no parallel runtime archive remains.

Booking, offers, invitations, public forms, household RSVP, event runtime,
assistance, rehearsal and private sales-demo credentials and authorities are
unchanged. Legal/help bodies and actual 404 policy remain authoritative.

### Shared platform boundaries

Marketing and admin already use React 19, TypeScript 6, Vite, TanStack Query,
Firebase, generated Catch tokens and `@catch/web-ui`. Their step rails now consume
the same `CatchButton` non-submitting/disabled semantics, retaining surface
callbacks and selected `aria-current="step"`. Existing package controls
own fields, toggles, tables, badges and empty states. Marketing `<dl>` facts,
admin operational summaries, pending-operation leases and domain validation
remain surface-owned because their contracts differ. No privileged admin imports
enter the public bundle, and no new Firebase/callable/repository tier is added.

Identity/claim/provider configuration inventory and public event dual-entry
boundaries are maintained in `docs/web_surface_architecture.md`. A shared Firebase
project is not proof of cross-origin sessions, linked providers, organiser
ownership or global roles. Public form entry remains low friction according to
its actual identity policy; existing required OTP boundaries remain unchanged.

### Remaining product and authority decisions

Content consolidation and retirement are authorised. Commercial availability,
provider integration support and production publication are distinct from this
source change. The site must not turn illustrative workflows into launch or
revenue promises. The next architecture pass can address shared platform
ownership without recreating duplicate marketing destinations.

## Open Decisions

- Preserve existing organiser canonical paths; city-scoped aliases do not
  authorise a new canonical URL convention.
- Static marketing-authored content uses typed TypeScript modules or validated
  JSON under `website/src/content/**`. Metadata is the first migrated owner;
  visible page-copy extraction remains incremental and must preserve route lazy
  loading through direct page-specific imports. A CMS remains deferred until a
  real non-engineering publishing workflow is approved.
- Decide which route review states are required for launch versus acceptable as
  manual review notes.
- Decide whether React Hook Form is worth adding during a specific long-form
  refactor after routing and server-state conventions are in place.

### Host landing

`/host/` renders the RbWebHostV2 board band for band on `@catch/web-ui`, on the
white ground: hero, find your page (the PlaybookHosts board's band: five format
cards, chips for four more formats and a "By organisation" row, each to its
`/host/<type>/` page, weddings or `/programmes/`; a `#night-<format>` link
still picks that night), where you are today (the first event, switch and
walkthrough pages), a night on Catch (chapters on a joined
timeline with the phone following), the iPad, the applicant board (replayable),
guests, growth links, layers (a segmented control over what Catch runs), pricing
(a slider over the 5% fee capped at ₹10,000), the FAQ and the free-trial start
band, then the short footer. `src/content/hostLanding.ts` owns the
board's copy; `features/host/ui/HostPage.tsx` composes the bands and
`useHostLandingController.ts` owns their state. The page has no stylesheet of its
own. Examples are illustrative and execute no booking, messaging, grouping or
payment. The start band's store badges begin the free trial in the app.

### Catch for weddings

`/weddings/` renders the RbWebWeddings board on `@catch/web-ui` in the
nights-out format: the running-order hero, why planners switch, one wedding
followed through six chapters (each interface excerpt names who is looking),
the team, messages and the family, pricing by headcount, the guided pilot with
the step-1 card, questions and the foot band. `src/content/weddings.ts` owns
the copy; `features/weddings` holds the page, the bands and the two-step
application controller. Every excerpt is illustrative and runs nothing.
`/weddings/apply/` (noindex) is step 2 and the sent state, taking step 1 from
the landing through `sessionStorage` in the same tab. Continue on step 1 posts
that step to `joinWaitlist` marked `stage: "started"`, in a request that
outlives the page, and the line beside the button says so. Send posts the whole
application under the same id, which completes the same record. A failed first
send never holds the person up, because Send carries both steps.

Four pages go further than the overview: `/weddings/guests/`,
`/weddings/hotels-and-transport/`, `/weddings/on-the-day/` and
`/weddings/privacy/`, drawn by one `WeddingsDetailPage` from
`src/content/weddingsPages.ts`. They claim only what runs; that file names what
was left out and why, and its test refuses those claims.

`/weddings/sample/` is an open sample wedding: one fictional Friday switched
between the planner, a guest, a driver, the hotel desk and the family
(`features/weddingSample`). Every view reads one state object, so they cannot
disagree, and all but the planner's board are the real link pages inside
`EmbeddedLinkPageContext`, which keeps the page to one main landmark. The state lives
in the page: nothing is requested, stored or uploaded. The hash names the view,
so a page can link to `/weddings/sample/#hotel`.

### Explore discovery

`/explore/` is the consumer event catalogue, sharing consumer navigation with
Home and Host. City, format, search, upcoming date and Catch Experience choices
round-trip through bounded, allowlisted URL parameters. Results use public event
records, are ordered by start time, and distinguish empty cities, filtered-out
results and unavailable feeds. External booking sources remain labelled.

The optional public event field `catchExperienceActivities` declares
`introductions`, `sharedActivities` or `rotations` offered through Catch. It is
not inferred from a format, booking integration, attendance or logistics.
Malformed or absent declarations omit the badge. Cards and event details show
the declared activities. Host authoring of this declaration is a separate product
integration; this website change adds its public contract and rendering only.
Local emulator and Storybook examples are illustrative, never production supply.
The former Explore dating landing sequence is replaced; the Home/Host positioning,
participation/privacy explanations and Host adoption circles remain. Claim trust
links now lead to Help rather than the retired Explore trust anchor.

### Organiser directory presentation

`/organizers/` uses the same consumer chrome, typography, cream background and
muted green controls as Home, Host and Explore. The directory leads with clubs,
communities and independent hosts. Search, city, activity and upcoming-event
filters stay prominent; ownership, guest rating and sort controls use a secondary
disclosure. Public profile status, permission-gated reviews and event evidence
remain available. Catch Experience is described as an event-level participation
badge rather than an organiser endorsement. Claiming and Host acquisition sit
below discovery results. Unavailable feeds withhold stale cards; empty markets
remain selectable. Allowlisted filters survive a Next.js document reload.
