"use client";
import {CatchButton, CatchPageBody, CatchStack, CatchText} from "@catch/web-ui";
import {routeRecoveryCopy as copy} from "../../../src/content/routeRecovery";
import {PageShell, WebsitePageMain} from "../../../src/shared/site";

/**
 * A private page that failed while open. It reports nothing, because the error
 * can hold what the page was showing, and it names no other page, because an
 * organizer's own form domain must never lead to the marketing site.
 */
export default function PrivatePageError() {
  return <PageShell>
    <WebsitePageMain>
      <CatchPageBody as="section" aria-labelledby="private-page-error-title" constrainToContentWidth gutter role="alert">
        <CatchStack align="center" gap={16}>
          <CatchText align="center" as="h1" id="private-page-error-title" variant="page-title">{copy.title}</CatchText>
          <CatchText align="center" as="p" tone="secondary" variant="body-lead">{copy.body}</CatchText>
          <CatchButton label={copy.retry} onPressed={() => window.location.reload()} />
        </CatchStack>
      </CatchPageBody>
    </WebsitePageMain>
  </PageShell>;
}
