import {CatchCtaSection} from "@catch/web-ui";
import {brand} from "@content/brand";
import {interpolateContent as fill} from "@content/interpolate";
import type {PlaybookGround} from "../../../content/playbook/playbookContract";
import {useStoreBadges} from "../../marketing/controllers/useAppDownloadCtas";
import {useFoundingPlaces} from "../../marketing/controllers/useFoundingPlaces";
import {AppDownloadQr} from "../../marketing/ui/AppDownloadQr";
import {AppLinkCapture} from "../../marketing/ui/AppLinkCapture";

export interface HostTrialStartProps {
  readonly id: string;
  readonly ground: PlaybookGround;
  readonly kicker?: string;
  readonly title: string;
  readonly lead?: string;
  /** The kicker and headline while a city has founding places: templates with {city} and {days}. */
  readonly founding: {readonly kicker?: string; readonly title?: string};
  /** This band's own address, which the QR code opens on the phone. */
  readonly pageHref: string;
}

/**
 * The trial page's first band. While a city has founding places the headline
 * is what they give, from the live counters. Phones get the store badges
 * right under it; wide pages the QR code in their place. "Text me the link"
 * follows either.
 */
export function HostTrialStart({id, ground, kicker, title, lead, founding, pageHref}: HostTrialStartProps) {
  const {city} = useFoundingPlaces();
  const stores = useStoreBadges("host_start_page", "host");
  return (
    <CatchCtaSection
      afterStores={<AppLinkCapture />}
      ground={ground}
      id={id}
      kicker={city && founding.kicker ? fill(founding.kicker, {city: city.label}) : kicker}
      lead={lead}
      level={1}
      stores={stores}
      storesWide={<AppDownloadQr app="host" value={`${brand.web.origin}${pageHref}`} />}
      title={city && founding.title ? fill(founding.title, {days: city.trialDays}) : title}
    />
  );
}
