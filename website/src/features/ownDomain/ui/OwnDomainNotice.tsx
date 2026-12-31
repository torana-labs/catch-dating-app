"use client";
import {CatchBandHeader, CatchButton, CatchStack, CatchSurface} from "@catch/web-ui";
import {notFoundCopy} from "../../../content/notFound";
import {routeRecoveryCopy} from "../../../content/routeRecovery";
import {onMainSite} from "../model/mainSite";
import {OwnDomainShell} from "./OwnDomainChrome";

/** What an address shows when no page is live on it, or when its page failed to open. */
export function OwnDomainNotice({kind}: {kind: "missing" | "failed"}) {
  const failed = kind === "failed";
  const [home, help] = [onMainSite(notFoundCopy.home), onMainSite(notFoundCopy.help)];
  return <OwnDomainShell id="top">
    <CatchSurface aria-labelledby="own-domain-notice-title" as="section" block="band">
      <CatchBandHeader align="center" kicker={failed ? undefined : notFoundCopy.kicker} kickerTone="primary"
        lead={failed ? routeRecoveryCopy.body : notFoundCopy.lead} level={1}
        title={failed ? routeRecoveryCopy.title : notFoundCopy.title} titleId="own-domain-notice-title" />
      <CatchStack collapseBelow="medium" direction="row" gap={12} wrap>
        {failed ? <CatchButton label={routeRecoveryCopy.retry} onPressed={() => window.location.reload()} /> : null}
        <CatchButton href={home.href} label={home.label} variant={failed ? "secondary" : "primary"} />
        <CatchButton href={help.href} label={help.label} variant="secondary" />
      </CatchStack>
    </CatchSurface>
  </OwnDomainShell>;
}
