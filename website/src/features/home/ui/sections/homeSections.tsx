import {
  CatchAppCaptureImage,
  CatchBadge,
  type CatchBandAction,
  CatchButton,
  CatchCardGrid,
  type CatchCardGridEntry,
  CatchCheckboxInput,
  CatchChip,
  CatchConsentNote,
  CatchCtaSection,
  type CatchCtaSectionTile,
  CatchFaqSection,
  CatchFeatureTile,
  CatchField,
  CatchForm,
  CatchGroundCard,
  CatchHeroSection,
  CatchLinkedText,
  CatchReviewItem,
  CatchScreenPreview,
  CatchSiteDock,
  CatchSplitSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import type {ReactNode} from "react";
import {homeCityAreas, homeFormats, homePageCopy as copy} from "@content/homePage";
import {brand} from "@content/brand";
import {interpolateContent as fill} from "@content/interpolate";
import {activePhoneCountry} from "@content/markets";
import {phoneFieldCopy} from "@content/phoneField";
import {guestAppActionLabel, guestAppHref, guestAppLive, whatsappChatCopy, whatsappChatHref} from "@content/site";
import {captureSlot, type CaptureSlots} from "../../../../shared/media/captureSlot";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../../shared/site";
import {AppDownloadQr} from "../../../marketing/ui/AppDownloadQr";
import {useAppDownloadCtas} from "../../../marketing/controllers/useAppDownloadCtas";
import {useFoundingHostOffer} from "../../../marketing/controllers/useFoundingHostOffer";
import {CityPicker} from "./CityPicker";
import type {HomeFilter, HomePageController} from "../../controllers/useHomePageController";
import {useAppNoticeController} from "../../../marketing/controllers/useAppNoticeController";
import {useLaunchNoticeController} from "../../controllers/useLaunchNoticeController";
import {useCityAlertsController} from "../../controllers/useCityAlertsController";
import {useHostReferralController, type HostReferralField} from "../../controllers/useHostReferralController";
import {formatGrounds} from "../../model/homeModel";
import {cityChromeLinks, footerCities} from "./cityChrome";
import type {DiscoveryFormatKey} from "../../../discovery/model/discoveryTypes";

type Home = HomePageController;
const filterValues: HomeFilter[] = ["all", ...homeFormats.map((item) => item.format)];

/**
 * The opening band. An open city leads with guests: the headline, the way to
 * its plans and the host link in the phone's first screen, with the soonest
 * plan floating over the app. A city that has not opened leads with hosts,
 * and the card under their buttons takes a guest's opening-day notice.
 */
function HomeHero({captures, home, offerOpen}: {captures: CaptureSlots; home: Home; offerOpen: boolean}) {
  const city = home.city.label;
  if (home.state === "launching") {
    const tablet = captureSlot(captures, "host-live-tablet", "eager");
    return (
      <CatchHeroSection
        actions={[{label: copy.launchHero.startAction, href: "/host/#start"}, {label: copy.launchHero.hostsAction, href: "/host/"}]}
        ground="indigo"
        id="home-hero"
        kicker={home.heroEyebrow}
        lead={offerOpen ? copy.launchHero.foundingBody : copy.launchHero.body}
        link={home.liveCity ? {label: fill(copy.soon.liveCityAction, {city: home.liveCity.label}), href: home.cityHref(home.liveCity.slug)} : undefined}
        media={tablet ? <CatchAppCaptureImage {...tablet} caption={undefined} tilt="left" /> : undefined}
        notice={{id: "whats-on", title: copy.soon.title, body: fill(copy.soon.lead, {coming: home.coming, city}), children: <LaunchNoticeForm home={home} />}}
        title={fill(copy.launchHero.title, {city})}
      />
    );
  }
  const explore = captureSlot(captures, "guest-explore", "eager");
  const plan = home.heroPlan;
  return (
    <CatchHeroSection
      actions={[
        {label: home.empty ? copy.hero.emptyAction : home.state === "thin" ? copy.hero.thinAction : fill(copy.hero.busyAction, {city}), href: "#whats-on"},
        {label: copy.hero.hostAction, href: "/host/"},
      ]}
      // The soonest real plan floats over the phone; there is none to show before a city has plans.
      aside={plan ? {
        title: plan.title,
        meta: plan.availability ? fill(copy.hero.chipMeta, {place: plan.place, availability: plan.availability}) : plan.place,
        date: {...plan.date, ground: plan.format ? formatGrounds[plan.format] : "paper"},
      } : undefined}
      ground="pink"
      id="home-hero"
      kicker={home.heroEyebrow}
      lead={copy.hero.body}
      // The board's proof line ("Every host verified · ★ … from … guests") waits for real data: nothing reads verified hosts
      // or a review count yet, so it is left out rather than shown with placeholders.
      media={explore ? <CatchAppCaptureImage {...explore} bleed caption={undefined} size="hero" tilt="left" /> : undefined}
      // Before the app is on a store, no "Coming soon" badges that capture nothing (leak 2): the notify card instead.
      notice={guestAppLive ? undefined : {title: copy.hero.notice.title, body: fill(copy.hero.notice.body, {city}), children: <AppNoticeForm compact home={home} />}}
      title={copy.hero.title}
    />
  );
}

/** "Whoever you are": six ways in, each to the city's plans, its new-to-the-city page or the band it names. */
function HomeEntries({home}: {home: Home}) {
  const city = home.city.label;
  const targets: Record<string, Pick<CatchCardGridEntry, "href" | "ground" | "icon">> = {
    new: {href: home.discovery.newToCity ?? home.plansHref, ground: "coral", icon: "location"},
    solo: {href: "#how", ground: "pink", icon: "person"},
    level: {href: home.plansHref, ground: "mint", icon: "trend"},
    friends: {href: home.plansHref, ground: "yellow", icon: "people"},
    daytime: {href: home.plansHref, ground: "indigo", icon: "anytime"},
    safety: {href: "#safety", ground: "ink", icon: "safety"},
  };
  return (
    <CatchCardGrid
      align="center"
      columns={6}
      id="first-plan"
      items={copy.entries.items.map((item) => ({id: item.id, title: item.id === "new" ? fill(copy.entries.items[0].title, {city}) : item.title, body: item.body,
        ...targets[item.id]}))}
      kicker={copy.entries.eyebrow}
      kind="entry"
      title={copy.entries.title}
    />
  );
}

/**
 * The city's format page for a card's format or a chip's word, where that
 * page exists (the board: "every format links to an indexable city page").
 */
const cardFormatPages: Record<string, DiscoveryFormatKey> = {run: "runClubs", courts: "racketSports", dinner: "supper", games: "quizNights", nightsOut: "nightlife"};
const chipFormatPages: Record<string, DiscoveryFormatKey> = {yoga: "studios", workshop: "workshops", "book club": "books", cycling: "outdoors"};
const formatPageHref = (home: Home, format: DiscoveryFormatKey | undefined) =>
  home.discovery.formats.find((link) => link.format === format)?.href;

/**
 * "Start with what you feel like doing": the formats, each to the city's
 * page for it, and more kinds as chips. A format with no page in the city
 * yet filters the city's plans instead (?format= and ?q= keep working). A
 * city with nothing in the next two weeks leaves the band out: every link
 * in it would open an empty list.
 */
function HomeFormats({home}: {home: Home}) {
  if (home.noPlans) return null;
  const city = home.city.label;
  // Only photos approved for the live site; a format without one shows its activity artwork (website-v2 README, #875).
  const photos: Partial<Record<string, string>> = {run: "/assets/events/social-run-music-hero-960.jpg", dinner: "/assets/marketing/home-dinner.jpg"};
  const chipDots = ["indigo", "yellow", "pink", "mint"] as const;
  return (
    <CatchCardGrid
      chips={copy.formats.chips.map((chip, index) => ({label: chip.label, dot: chipDots[index % chipDots.length],
        href: formatPageHref(home, chipFormatPages[chip.search]) ?? `${home.exploreHref}?q=${encodeURIComponent(chip.search)}`}))}
      columns={5}
      id="formats"
      items={copy.formats.cards.map((card) => ({
        id: card.format, title: card.title, body: card.body, more: fill(card.more, {city}),
        href: formatPageHref(home, cardFormatPages[card.format]) ?? `${home.exploreHref}?format=${card.format}`,
        ground: formatGrounds[card.format], format: card.format, photoUrl: photos[card.format],
      }))}
      kicker={copy.formats.eyebrow}
      kickerAccent="mint"
      kind="format"
      layout="rail"
      lead={copy.formats.lead}
      title={copy.formats.title}
    />
  );
}

/** The format chips of a busy city, and the line that says what is shown. */
function PlanFilters({home}: {home: Home}) {
  const note = home.plans.length ? <CatchText aria-live="polite" as="p" tone="secondary" variant="body-small">{home.note}</CatchText> : null;
  if (home.state !== "busy" || home.unavailable) return note;
  return (
    <CatchStack gap={12}>
      <CatchStack aria-label={copy.week.filters} direction="row" gap={8} role="radiogroup" wrap>
        {filterValues.map((value) => (
          <CatchChip colourWhenSelected dot={value === "all" || value === "other" ? undefined : value} key={value} kind="choice"
            label={value === "all" ? copy.week.everything : homeFormats.find((item) => item.format === value)?.name ?? value}
            onPressed={() => home.setFilter(value)} selected={home.filter === value} />
        ))}
      </CatchStack>
      {note}
    </CatchStack>
  );
}

/**
 * An open city's plans: this week, or the next two weeks when the week is
 * quiet or the city is thin. With nothing in the next two weeks the band is
 * the WhatsApp sign-up instead, never a heading over an empty list. A busy
 * city ends with a button to everything under its cards. The header's city
 * picker switches city; the band lists no other cities (21 Nov 2026).
 */
function HomePlans({home}: {home: Home}) {
  const city = home.city.label;
  const areas = homeCityAreas[home.city.marketSlug];
  const thin = home.state === "thin";
  if (home.empty) return <HomeSignUp home={home} />;
  return (
    <CatchCardGrid
      empty={{title: home.note}}
      filters={<PlanFilters home={home} />}
      // A thin week offers new plans on WhatsApp under the cards (the board's .inline bar).
      footer={thin && !home.unavailable ? <CityAlertsBar home={home} /> : undefined}
      ground="paper"
      id="whats-on"
      items={home.plans.map((plan) => ({
        id: plan.key, href: plan.href, title: plan.title, label: plan.label, format: plan.format, detail: plan.detail,
        price: plan.price, availability: plan.availability, photoUrl: plan.photoUrl, posterLabel: plan.posterLabel, date: plan.date,
      }))}
      // A city that could not be read carries no count and is never called new.
      kicker={home.unavailable ? undefined : home.upcoming ? copy.week.upcomingEyebrow : home.weekCount > 1 ? fill(copy.week.eyebrow, {count: home.weekCount}) :
        home.weekCount ? copy.week.eyebrowOne : fill(copy.week.eyebrowNew, {city})}
      kind="plan"
      layout="rail"
      lead={thin ? fill(copy.week.thinLead, {city}) : areas ? fill(copy.week.lead, {areas}) : fill(copy.week.leadNoAreas, {city})}
      // A thin city already shows every plan; a busy one links to all of them under the cards.
      actions={thin || home.unavailable ? undefined : [{
        label: home.weekCount === 1 ? fill(copy.week.seeAllOne, {city}) : fill(copy.week.seeAll, {count: home.weekCount, city}),
        href: home.exploreHref, variant: "secondary",
      }]}
      title={fill(home.upcoming ? copy.week.upcomingTitle : copy.week.title, {city})}
    />
  );
}

/**
 * A city with nothing in the next two weeks: the WhatsApp sign-up for its
 * first plans. One column: the words, the number and button on one row, and
 * the fine print. The page's host band speaks to hosts.
 */
function HomeSignUp({home}: {home: Home}) {
  const city = home.city.label;
  const words = copy.week;
  return (
    <CatchCtaSection
      capture={<CityAlertsForm home={home} />}
      ground="paper"
      id="whats-on"
      kicker={fill(words.eyebrowNew, {city})}
      lead={fill(words.emptyLead, {city})}
      title={fill(words.emptyTitle, {city})}
    />
  );
}

/** A form's consent line with the privacy policy linked at its end (issue #2144). */
function ConsentLine({privacy, text}: {privacy: string; text: string}) {
  return <CatchConsentNote href="/privacy/" linkLabel={privacy} text={text} />;
}

/**
 * A lead form's outcome: its confirmation, or why the send did not go
 * through, announced either way. It keeps the ground's ink (the danger red
 * does not hold its contrast on the mint panel); the button beside it offers
 * to try again.
 */
function LeadStatus({problem, sent}: {problem: string | null; sent: string | null}) {
  return <CatchText aria-live="polite" as="p" role="status" variant="body">{sent ?? problem ?? ""}</CatchText>;
}

/**
 * A thin week's "Want to hear first?" bar (the board's .inline): a WhatsApp
 * number for new plans in the city, sent as a city alerts lead. The words sit
 * beside the number and the button; they stack on a phone. After a failed
 * send the button offers to try again with the same request.
 */
function CityAlertsBar({home}: {home: Home}) {
  const city = home.city.label;
  const words = copy.alerts;
  return (
    <CatchGroundCard ground="white">
      <CatchStack gap={12}>
        <CatchText as="p" variant="body"><CatchText as="span" variant="label-action">{words.title}</CatchText> {fill(words.body, {city})}</CatchText>
        <CityAlertsForm home={home} />
      </CatchStack>
    </CatchGroundCard>
  );
}

/**
 * The city alerts form itself: the number and the button on one row (they
 * stack on a phone), the consent line under them, then the outcome. Whatever
 * introduces it sits above it, never beside it (21 Nov 2026).
 */
function CityAlertsForm({home}: {home: Home}) {
  const city = home.city.label;
  const alerts = useCityAlertsController({label: city, slug: home.city.slug, source: home.citySource});
  const words = copy.alerts;
  return (
    <CatchStack gap={8}>
      {alerts.sent ? null : (
        <CatchForm aria-label={words.title} noValidate onSubmit={alerts.handleSubmit} pending={alerts.submitting}>
          <CatchStack gap={8}>
            <CatchStack direction="row" gap={8} railWidth="fit">
              <CatchField copy={phoneFieldCopy} countryCode={activePhoneCountry} errorText={alerts.phoneProblem} inputHint={words.phoneHint}
                inputMode={alerts.submitting ? "inactive" : "editable"} labelMode="hidden" onChanged={alerts.setPhone}
                recipe="phone" required title={words.phone} value={alerts.phone} />
              <CatchButton label={alerts.sendProblem ? words.retry : words.action} onPressed={() => undefined}
                status={alerts.submitting ? "loading" : "idle"} type="submit" />
            </CatchStack>
            <ConsentLine privacy={words.privacy} text={words.consent} />
          </CatchStack>
        </CatchForm>
      )}
      <LeadStatus problem={alerts.sendProblem} sent={alerts.sent ? fill(words.sent, {city}) : null} />
    </CatchStack>
  );
}

/** "Here for the plans?": what the person would come to if they say, one WhatsApp message on opening day, news only if ticked. */
function LaunchNoticeForm({home}: {home: Home}) {
  const city = home.city.label;
  const notice = useLaunchNoticeController(city, undefined, {slug: home.city.slug, source: home.citySource});
  return (
    <CatchStack gap={12}>
      {notice.joined ? null : (
        <CatchForm noValidate onSubmit={notice.handleSubmit} pending={notice.sending}>
          <CatchStack gap={12}>
            <CatchStack gap={8}>
              <CatchText as="span" id="launch-interests" variant="label-action">{copy.notice.interests}</CatchText>
              <CatchStack aria-labelledby="launch-interests" direction="row" gap={8} role="group" wrap>
                {copy.notice.interestOptions.map((option) => (
                  <CatchChip disabled={notice.sending} key={option.id} label={option.label} onPressed={() => notice.toggleInterest(option.id)}
                    selected={notice.interests.includes(option.id)} size="sm" />
                ))}
              </CatchStack>
            </CatchStack>
            <CatchField copy={phoneFieldCopy} countryCode={activePhoneCountry} errorText={notice.status.tone === "is-error" ? notice.status.message : null}
              inputHint={copy.notice.phoneHint} inputMode={notice.sending ? "inactive" : "editable"} labelMode="hidden" onChanged={notice.setPhone}
              recipe="phone" required title={copy.notice.phone} value={notice.phone} />
            <CatchCheckboxInput label={fill(copy.notice.marketing, {city})} onChanged={notice.sending ? null : notice.setMarketing} value={notice.marketing} />
            <CatchButton fill label={copy.notice.action} onPressed={() => undefined} status={notice.sending ? "loading" : "idle"} type="submit" />
            <ConsentLine privacy={copy.notice.privacy} text={copy.notice.consent} />
          </CatchStack>
        </CatchForm>
      )}
      <CatchText aria-live="polite" as="p" role="status" variant="body">{notice.status.tone === "is-success" ? notice.status.message : ""}</CatchText>
    </CatchStack>
  );
}

/**
 * The host band: in a busy city it follows the proof; in a thin or launching
 * city it moves up to third place, with the founding-host offer while the
 * city's counter reads open. A launching city's hero already shows the
 * tablet, so the band keeps to its words there.
 */
function HomeHosts({captures, home, offerOpen}: {captures: CaptureSlots; home: Home; offerOpen: boolean}) {
  const early = home.state !== "busy";
  const tablet = captureSlot(captures, "host-live-tablet");
  const media = home.state !== "launching" && tablet ?
    <CatchAppCaptureImage {...tablet} caption={undefined} tilt="left" /> : undefined;
  const actions: CatchBandAction[] = early ?
    [{label: copy.host.trial, href: "/host/#start"}, {label: copy.host.whatsapp, href: whatsappChatHref(whatsappChatCopy.hostQuestionMessage), newTab: true}] :
    [{label: copy.host.trial, href: "/host/#start"}, {label: copy.host.action, href: "/host/"}];
  return (
    <CatchSplitSection
      actions={actions}
      body={copy.host.fees}
      flush={media != null}
      ground="indigo"
      id="hosts"
      kicker={copy.host.eyebrow}
      lead={copy.host.body}
      media={media}
      metric={early && offerOpen ? {...copy.host.founding, note: fill(copy.host.founding.note, {city: home.city.label})} : undefined}
      title={copy.host.title}
    />
  );
}

/** How a night works: three steps beside the checked-in screen. */
function HomeNight({captures}: {captures: CaptureSlots}) {
  const checkedIn = captureSlot(captures, "guest-checked-in-quiz");
  return (
    <CatchSplitSection
      flush={checkedIn != null}
      ground="ink"
      id="how"
      kicker={copy.story.eyebrow}
      lead={copy.story.lead}
      media={checkedIn ? <CatchAppCaptureImage {...checkedIn} caption={undefined} size="md" tilt="right" /> : undefined}
      steps={copy.story.steps}
      title={copy.story.title}
    />
  );
}

/**
 * Proof: what is in place, a way to the whole safety page and an approved
 * photo of a table; a real review joins the photo only when a guest who booked
 * has written one.
 */
function HomeProof({home}: {home: Home}) {
  const review = home.review;
  return (
    <CatchSplitSection
      actions={[{label: copy.safety.action, href: "/safety/", variant: "secondary"}]}
      align="start"
      checks={copy.safety.checks}
      id="safety"
      kicker={copy.safety.eyebrow}
      kickerAccent="pink"
      lead={copy.safety.lead}
      media={(
        <CatchStack gap={16}>
          <CatchScreenPreview image={copy.safety.photo} kind="photo" semanticsLabel={copy.safety.photoAlt} />
          {review ? (
            <CatchReviewItem badge={<CatchBadge label={copy.safety.verified} size="sm" tone="success" />} body={review.comment} meta={review.eventTitle}
              name={review.reviewerName} rating={review.rating} ratingLabel={fill(copy.safety.rating, {rating: review.rating})} variant="card" />
          ) : null}
        </CatchStack>
      )}
      title={copy.safety.title}
    />
  );
}

/**
 * The organizers band: up to four roomy cards, each with the next plan on its
 * own strip and a button to the organizer's page, where following happens;
 * phones swipe through them. Only the organizers Settings → Discovery lets it
 * show, left out while the city has fewer than its minimum, and the mint
 * "Claim your page" tile takes the last place only when the setting offers it.
 */
function HomeOrganizers({home}: {home: Home}) {
  const city = home.city.label;
  const words = copy.organizers;
  if (home.organizers.length === 0) return null;
  const claim = home.organizersClaimAction ? words.claimTile : null;
  return (
    <CatchCardGrid
      columns={4}
      ground="paper"
      id="organizers"
      items={home.organizers.slice(0, claim ? 3 : 4).map((organizer) => {
        const open = organizer.action.kind === "claim" ? words.claim : words.open;
        return {
          id: organizer.key, ground: "white", name: organizer.name, subtitle: organizer.subtitle, initials: organizer.initials, logoUrl: organizer.logoUrl,
          monogramGround: organizer.monogramGround, next: organizer.next, footnote: organizer.footnote, href: organizer.href,
          action: organizer.action.kind === "none" ? undefined : (
            <CatchButton fullWidth href={organizer.action.href} label={open} semanticsLabel={`${open}: ${organizer.name}`} size="sm" variant="secondary" />
          ),
        };
      })}
      kicker={fill(home.live ? words.liveEyebrow : words.soonEyebrow, {city})}
      kind="org"
      last={claim ? <CatchFeatureTile body={claim.body} ground="mint" link={{label: claim.action, href: "/claim/"}} title={fill(claim.title, {city})} /> : undefined}
      // Cards with a page to open swipe on a phone; before launch there is nothing to press, so they stack.
      layout={home.organizers.some((organizer) => organizer.href) ? "rail" : undefined}
      lead={words.lead}
      title={home.live ? words.liveTitle : words.soonTitle}
    />
  );
}

/**
 * "Get notified": one WhatsApp message when the app launches, new plans only
 * if ticked. Compact, in the hero's notify card, the number and the button
 * share a row (they stack on a phone).
 */
function AppNoticeForm({compact = false, home}: {compact?: boolean; home: Home}) {
  const city = home.city.label;
  const notice = useAppNoticeController(city, undefined, {slug: home.city.slug, source: home.citySource});
  const notify = copy.app.notify;
  const field = (
    <CatchField copy={phoneFieldCopy} countryCode={activePhoneCountry} errorText={notice.status.tone === "is-error" ? notice.status.message : null}
      inputHint={notify.phoneHint} inputMode={notice.sending ? "inactive" : "editable"} labelMode="hidden" onChanged={notice.setPhone}
      recipe="phone" required title={notify.phone} value={notice.phone} />
  );
  const submit = (
    <CatchButton label={notify.action} onPressed={() => undefined} size={compact ? "sm" : "lg"} status={notice.sending ? "loading" : "idle"} type="submit" />
  );
  return (
    <CatchStack gap={12}>
      {notice.joined ? null : (
        <CatchForm noValidate onSubmit={notice.handleSubmit} pending={notice.sending}>
          <CatchStack gap={compact ? 8 : 12}>
            {compact ? <CatchStack collapseBelow="medium" direction="row" gap={8} railWidth="fit">{field}{submit}</CatchStack> : field}
            <CatchCheckboxInput label={fill(notify.newPlans, {city})} onChanged={notice.sending ? null : notice.setNewPlans} value={notice.newPlans} />
            {compact ? null : <CatchStack align="start">{submit}</CatchStack>}
            <ConsentLine privacy={notify.privacy} text={notify.consent} />
          </CatchStack>
        </CatchForm>
      )}
      <CatchText aria-live="polite" as="p" role="status" variant="body">{notice.status.tone === "is-success" ? notice.status.message : ""}</CatchText>
    </CatchStack>
  );
}

/**
 * The app band (the board's bento): what the app does in tiles around the
 * notice, or the store badges and QR code once it is on a store (CAT-204).
 * The Book tile's small card is the soonest real plan, when there is one.
 */
function HomeApp({downloadUrl, home}: {downloadUrl?: string; home: Home}) {
  const stores = useAppDownloadCtas({placement: "home_app_band"});
  const tiles = copy.app.tiles;
  const plan = home.heroPlan;
  const bento: CatchCtaSectionTile[] = [
    {id: "book", ground: "coral", ...tiles.book, aside: plan ? (
      <CatchStack gap={2}>
        <CatchText as="span" variant="label-badge">{plan.title}</CatchText>
        <CatchText as="span" variant="body-meta">{fill(copy.app.bookCard, {when: plan.when, price: plan.price})}</CatchText>
      </CatchStack>
    ) : undefined},
    {id: "reminders", ground: "yellow", ...tiles.reminders},
    {id: "chat", ground: "ink", ...tiles.chat},
    {id: "follow", ground: "mint", ...tiles.follow},
    {id: "solo", ground: "pink", ...tiles.solo, wide: true},
    {id: "free", ground: "magenta", ...tiles.free, wide: true},
  ];
  if (guestAppLive) {
    return (
      <CatchCtaSection
        id="app"
        kicker={copy.app.eyebrow}
        lead={copy.app.body}
        stores={stores.map((store) => ({badgeSrc: store.badgeSrc, comingSoon: store.comingSoon, href: store.href || undefined, label: store.accessibleLabel,
          onClick: store.onClick, size: "l", store: store.store}))}
        storesWide={<AppDownloadQr app="guest" value={downloadUrl ?? `${brand.web.origin}/#app`} />}
        tiles={bento}
        title={copy.app.title}
        titleSize="feature"
      />
    );
  }
  return (
    <CatchCtaSection capture={<AppNoticeForm home={home} />} id="app" kicker={copy.app.soonEyebrow} tiles={bento} title={copy.app.soonTitle} titleSize="feature" />
  );
}

/**
 * "Know a host": the canvas's referral form beside the panel's copy. The
 * person's name and WhatsApp number, then the host's name, their Instagram or
 * website and how the person knows them, sent as a referral lead with the
 * page's city; staff follow up on WhatsApp. After a failed send the button
 * offers to try again with the same request.
 */
function HostReferralForm({home}: {home: Home}) {
  const refer = useHostReferralController({label: home.city.label, slug: home.city.slug, source: home.citySource});
  const words = copy.refer;
  const field = (name: HostReferralField, title: string, autoComplete?: string) => {
    const shared = {errorText: refer.problem(name), inputHint: title, inputMode: refer.submitting ? "inactive" as const : "editable" as const,
      labelMode: "hidden" as const, onChanged: refer.set(name), required: true, title, value: refer.answers[name]};
    return name === "phone" ?
      <CatchField {...shared} copy={phoneFieldCopy} countryCode={activePhoneCountry} recipe="phone" /> :
      <CatchField {...shared} autoComplete={autoComplete} recipe="input" />;
  };
  return (
    <CatchStack gap={12}>
      {refer.sent ? null : (
        <CatchForm aria-label={words.title} noValidate onSubmit={refer.handleSubmit} pending={refer.submitting}>
          <CatchStack gap={12}>
            <CatchStack collapseBelow="medium" direction="row" equal gap={8}>{field("fullName", words.name, "name")}{field("phone", words.phone)}</CatchStack>
            <CatchStack collapseBelow="medium" direction="row" equal gap={8}>{field("hostName", words.hostName, "off")}{field("hostLink", words.hostLink, "off")}</CatchStack>
            {field("relationship", words.relationship, "off")}
            <CatchCheckboxInput label={fill(words.newPlans, {city: home.city.label})} onChanged={refer.submitting ? null : refer.setNewPlans}
              value={refer.newPlans} />
            <CatchStack align="start">
              <CatchButton label={refer.sendProblem ? words.retry : words.action} onPressed={() => undefined} status={refer.submitting ? "loading" : "idle"} type="submit" />
            </CatchStack>
            <ConsentLine privacy={words.privacy} text={words.consent} />
          </CatchStack>
        </CatchForm>
      )}
      <LeadStatus problem={refer.sendProblem} sent={refer.sent ? refer.sentMessage : null} />
    </CatchStack>
  );
}

/** The mint refer panel: a guest introduces a host through the referral form. */
function HomeRefer({home}: {home: Home}) {
  return (
    <CatchCtaSection
      form={<HostReferralForm home={home} />}
      ground="mint"
      id="refer"
      kicker={copy.refer.eyebrow}
      lead={copy.refer.lead}
      title={copy.refer.title}
    />
  );
}

function HomeFaq() {
  return (
    <CatchFaqSection
      id="faq"
      items={copy.faq.items.map((item) => ({id: item.id, question: item.question, answer: "link" in item ? (
        <CatchLinkedText parts={[`${item.answer} `, {...item.link, arrow: true}]} />
      ) : guestAppLive && "liveAnswer" in item ? item.liveAnswer : item.answer}))}
      kicker={copy.faq.eyebrow}
      title={copy.faq.title}
    />
  );
}

/**
 * The homepage, band for band as the playbook's homepage board, in the
 * city's state: the site header with the city picker, the hero, the entry
 * tiles, an open city's plans (a launching city takes the notice in its
 * hero), the host band early in a thin or launching city, the formats, how a night works, the proof, the host band
 * late in a busy city, the organizers, the app band, the refer panel, the
 * FAQ, the footer and the phone action bar. It arranges the
 * library's section components and binds the controller's view of the city.
 */
export function HomePageSections({captures, downloadUrl, home}: {captures: CaptureSlots; home: Home; downloadUrl?: string}) {
  const early = home.state !== "busy";
  // The founding offer shows only while the city's public counter reads open, never a place that is gone.
  const offerOpen = useFoundingHostOffer(early ? home.marketId : undefined);
  const chrome = cityChromeLinks(home.city, home.discovery);
  // Without plans the band is a sign-up, so the phone bar's main action goes there and "See plans" gives way to hosting.
  const plansBand = home.live && !home.empty;
  return (
    <>
      <PublicSiteHeader
        actions={<CityPicker cities={home.cities} onChoose={home.chooseCity} selected={home.city} />}
        newToCity={chrome.newToCity}
        showWhatsOn={home.showWhatsOn}
        whatsOnHref={home.exploreHref}
        // On phones the site dock carries Get notified, so the header keeps to the city and the menu.
        wideActions={<CatchButton href="#app" label={copy.header.app} size="sm" />}
      />
      <WebsitePageMain id="top">
        <HomeHero captures={captures} home={home} offerOpen={offerOpen} />
        <HomeEntries home={home} />
        {home.live ? <HomePlans home={home} /> : null}
        {early ? <HomeHosts captures={captures} home={home} offerOpen={offerOpen} /> : null}
        <HomeFormats home={home} />
        <HomeNight captures={captures} />
        <HomeProof home={home} />
        {early ? null : <HomeHosts captures={captures} home={home} offerOpen={offerOpen} />}
        <HomeOrganizers home={home} />
        <HomeApp downloadUrl={downloadUrl} home={home} />
        <HomeRefer home={home} />
        <HomeFaq />
      </WebsitePageMain>
      <PublicSiteFooter appHref={guestAppHref} cities={footerCities(home.cities)} cityFormats={chrome.cityFormats} exploreHref={home.exploreHref}
        showWhatsOn={home.showWhatsOn} />
      <CatchSiteDock
        label={copy.dock.label}
        primary={{label: guestAppActionLabel, href: plansBand ? "#app" : "#whats-on", accent: "pink"}}
        secondary={plansBand ? {label: copy.dock.plans, href: "#whats-on"} : {label: copy.hero.hostAction, href: "/host/"}}
      />
    </>
  );
}
