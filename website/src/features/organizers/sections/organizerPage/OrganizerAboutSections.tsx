import {
  CatchAvatar,
  CatchBandHeader,
  CatchButton,
  CatchGroundCard,
  CatchIndexRow,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {useId, type ReactNode} from "react";
import {organizerPageCopy as copy} from "../../../../content/organizerPage";
import type {OrganizerPageController} from "../../useOrganizerPageController";

/** About: in the organizer's words, then a row for each fact and who runs it. */
export function OrganizerAboutSection({controller}: {controller: OrganizerPageController}) {
  const {about} = controller.view;
  if (!about.text && !about.facts.length && !about.host) return null;
  return (
    <CatchStack gap={8} id="about">
      <CatchSection dividers="none" title={copy.aboutTitle}>
        {about.text ? <CatchText as="p" variant="body">{about.text}</CatchText> : null}
      </CatchSection>
      <CatchSection>
        {about.formats.length ? <CatchIndexRow body={about.formats.join(", ")} density="regular" title="What they do" wrap /> : null}
        {about.facts.map((fact) => <CatchIndexRow body={fact.value} density="regular" key={`${fact.label}-${fact.value}`} title={fact.label} wrap />)}
        {about.host ? <CatchIndexRow density="regular" leading={<CatchAvatar initials={about.host.initials} name={about.host.name} size={40} />}
          subtitle={about.host.role} title={about.host.name} wrap /> : null}
      </CatchSection>
    </CatchStack>
  );
}

/**
 * Generated pages only, at the top of the main column: a plain card on
 * indigo that says what claiming does and offers the other way out, asking
 * for the page to come down (listings plan B4, 19 Nov 2026), then the way
 * into the claim flow on /claim/ (or that a claim is being reviewed).
 */
export function OrganizerClaimSection({controller}: {controller: OrganizerPageController}) {
  const {claim} = controller.view;
  const titleId = `${useId()}-title`;
  if (!claim) return null;
  const words = copy.claim;
  return (
    <CatchGroundCard aria-labelledby={titleId} as="section" ground="indigo" id="claim" padding="spacious">
      <CatchStack gap={16}>
        <CatchBandHeader ground="indigo" lead="Claim this page to edit it, add events and take bookings." size="profile" title={words.title} titleId={titleId} />
        {claim.pending ? <CatchText as="p" variant="label-action">{words.pending}</CatchText> : null}
        <CatchStack align="center" direction="row" gap={12} wrap>
          {claim.href ? <CatchButton href={claim.href} label={words.action} onPressed={controller.openClaim} size="lg" /> : null}
        </CatchStack>
      </CatchStack>
    </CatchGroundCard>
  );
}

/** The foot of the page: who made it, and the way to report it or manage it. */
export function OrganizerPageFooter({controller, owner}: {controller: OrganizerPageController; owner?: ReactNode}) {
  const {footer, kind, report} = controller.view;
  return (
    // Not a <footer>: the site footer is the page's one contentinfo landmark.
    <CatchStack dividerAbove gap={8}>
      <CatchText as="p" tone="secondary" variant="body-small">{footer.line}</CatchText>
      {kind === "claimed" ? (
        <CatchStack align="center" direction="row" gap={16} wrap>
          <CatchButton href={footer.href} label={footer.link} recipe="text" />
          <CatchButton href={report.href} label="Report this page" recipe="text" tone="neutral" />
        </CatchStack>
      ) : null}
      {owner}
    </CatchStack>
  );
}
