import {CatchSiteDock} from "@catch/web-ui";
import {guestPhoneBarCopy as copy, whatsappChatCopy, whatsappChatHref} from "@content/site";
import {useMemo} from "react";
import {trackSiteCtaClick} from "../../../shared/site/siteTracking";
import {useOwnLinkOnScreen} from "../controllers/useOwnLinkOnScreen";

/**
 * The phone bar of a guest page: the way to the plans, and a person on
 * WhatsApp. Out of sight while the page's own button for the plans is on
 * screen. `source` names the page in the click's label.
 */
export function GuestPhoneBar({href, label = copy.plans, source}: {href: string; label?: string; source: string}) {
  const hrefs = useMemo(() => [href], [href]);
  const concealed = useOwnLinkOnScreen(hrefs);
  const whatsapp = whatsappChatHref(whatsappChatCopy.generalMessage);
  return (
    <CatchSiteDock
      concealed={concealed}
      label={copy.label}
      primary={{label, href, onClick: () => trackSiteCtaClick(`${source}_phone_bar_plans`, href)}}
      whatsapp={{label: copy.whatsapp, href: whatsapp, onClick: () => trackSiteCtaClick(`${source}_phone_bar_whatsapp`, whatsapp)}}
    />
  );
}
