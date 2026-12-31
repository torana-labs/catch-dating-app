import {CatchButton, CatchCtaSection, CatchLinkedText, CatchStack} from "@catch/web-ui";
import {brand} from "@content/brand";
import {hostStartCopy as copy} from "@content/hostStart";
import {hostWebAppHref, hostWebAppOrigin} from "@content/hostWebApp";
import {interpolateContent as fill} from "@content/interpolate";
import type {PlaybookGround} from "../../../content/playbook/playbookContract";
import {useStoreBadges} from "../../marketing/controllers/useAppDownloadCtas";
import {useFoundingPlaces} from "../../marketing/controllers/useFoundingPlaces";
import {AppDownloadQr} from "../../marketing/ui/AppDownloadQr";
import {AppLinkCapture} from "../../marketing/ui/AppLinkCapture";
import {HostSignUp} from "./HostSignUp";

export interface HostTrialStartProps {
  readonly id: string;
  readonly ground: PlaybookGround;
  readonly kicker?: string;
  readonly title: string;
  readonly lead?: string;
  /** The kicker and headline while a city has founding places: templates with {city} and {days}. */
  readonly founding: {readonly kicker?: string; readonly title?: string};
  /** What the free days turn into, as ticked lines under the lead. */
  readonly terms?: readonly string[];
  /** This band's own address, which the QR code opens on the phone. */
  readonly pageHref: string;
  /** Where the Host app opens in a browser (content/hostWebApp.ts); null hides it. A story shows it on. */
  readonly webAppOrigin?: string | null;
}

/** "Open in your browser" beside the store buttons, and "Sign in" for hosts who already have the app. Both stay away until the address is confirmed. */
function BrowserApp({href}: {href: string}) {
  return (
    <CatchStack align="start" gap={8}>
      <CatchButton href={href} label={copy.app.open} variant="secondary" />
      <CatchLinkedText parts={[copy.app.signInLead, " ", {label: copy.app.signIn, href}]} tone="primary" />
    </CatchStack>
  );
}

/**
 * The trial page's first band. While a city has founding places the headline
 * is what they give, from the live counters. Phones get the store badges
 * right under it; wide pages the QR code in their place, then "Text me the
 * link". Signing up in the browser is beside them, or under them on a phone.
 */
export function HostTrialStart({id, ground, kicker, title, lead, founding, terms, pageHref, webAppOrigin = hostWebAppOrigin}: HostTrialStartProps) {
  const {city} = useFoundingPlaces();
  const stores = useStoreBadges("host_start_page", "host");
  const browser = hostWebAppHref("/", webAppOrigin);
  return (
    <CatchCtaSection
      afterStores={<CatchStack gap={16}>{browser ? <BrowserApp href={browser} /> : null}<AppLinkCapture /></CatchStack>}
      form={<HostSignUp />}
      ground={ground}
      id={id}
      kicker={city && founding.kicker ? fill(founding.kicker, {city: city.label}) : kicker}
      lead={lead}
      level={1}
      stores={stores}
      storesWide={<AppDownloadQr app="host" value={`${brand.web.origin}${pageHref}`} />}
      ticks={terms}
      title={city && founding.title ? fill(founding.title, {days: city.trialDays}) : title}
    />
  );
}
