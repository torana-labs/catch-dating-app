"use client";
import {useEffect} from "react";
import {CatchButton, CatchPageBody, CatchStack, CatchText} from "@catch/web-ui";
import {reportCaughtError} from "@catch/web-config/errorReporting";
import {availabilityCopy} from "../src/content/availability";
import {routeRecoveryCopy} from "../src/content/routeRecovery";
import {PublicProviders} from "../src/app/next/PublicProviders";
import {PageShell, PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../src/shared/site";

/** Render failures after the proxy's catalog preflight, such as the public read
 * bound being crossed between the two reads. Next keeps the 500 status. */
export default function PublicRouteError({error}: {error: Error}) {
  useEffect(() => reportCaughtError(error), [error]);
  return <PublicProviders pathname="/" catalog={{listings: [], readAt: 0}} live={false}>
    <PageShell pageClassName="not-found-page">
      <PublicSiteHeader />
      <WebsitePageMain id="top">
        <CatchPageBody as="section" aria-labelledby="public-route-error-title" constrainToContentWidth gutter role="alert">
          <CatchStack align="center" gap={16}>
            <CatchText align="center" as="h1" id="public-route-error-title" variant="page-title">{availabilityCopy.title}</CatchText>
            <CatchText align="center" as="p" tone="secondary" variant="body-lead">{availabilityCopy.body}</CatchText>
            <CatchStack direction="row" gap={12} justify="center" wrap>
              <CatchButton label={availabilityCopy.retry} onPressed={() => window.location.reload()} />
              <CatchButton href="/" label={routeRecoveryCopy.home} variant="secondary" />
            </CatchStack>
          </CatchStack>
        </CatchPageBody>
      </WebsitePageMain>
      <PublicSiteFooter />
    </PageShell>
  </PublicProviders>;
}
