import {
  CatchAvatar,
  CatchBandHeader,
  CatchButton,
  CatchGroundCard,
  CatchIndexRow,
  CatchNoteCard,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {useId, type ReactNode} from "react";
import {unclaimedListingCopy as unclaimed} from "../../../../../content/organizerPage";
import {organizerPageHeadings as headings} from "../../../../../shared/pages/generated/publicPageLayout";
import type {OrganizerPageView} from "../../../model/organizerPageView";

/** The team's short notes: the pinned one first, then the newest. */
export function OrganizerNotesSection({notes}: {notes: OrganizerPageView["notes"]}) {
  return (
    <CatchSection dividers="none" size="lg" title={headings.notes}>
      <CatchStack gap={12} id="notes">
        {notes.map((note) => <CatchNoteCard body={note.body} key={note.key} pinned={note.pinned} when={note.when} />)}
      </CatchStack>
    </CatchSection>
  );
}

/** About: their own words, then a row for each fact and who runs it. */
export function OrganizerAboutSection({about}: {about: OrganizerPageView["about"]}) {
  return (
    <CatchStack gap={8} id="about">
      <CatchSection dividers="none" size="lg" title={headings.about}>
        {about.text ? <CatchText as="p" variant="body-lead">{about.text}</CatchText> : null}
      </CatchSection>
      {about.facts.length || about.host ? (
        <CatchSection>
          {about.facts.map((fact) => <CatchIndexRow body={fact.value} density="regular" key={`${fact.label}-${fact.value}`} title={fact.label} wrap />)}
          {about.host ? <CatchIndexRow density="regular" leading={<CatchAvatar initials={about.host.initials} name={about.host.name} size={40} />}
            subtitle={about.host.role} title={about.host.name} wrap /> : null}
        </CatchSection>
      ) : null}
    </CatchStack>
  );
}

/**
 * An unclaimed page only: what claiming does and the way into it on /claim/,
 * or that a claim is being reviewed.
 */
export function OrganizerClaimSection({claim, onClaim}: {claim: NonNullable<OrganizerPageView["claim"]>; onClaim: () => void}) {
  const titleId = `${useId()}-title`;
  return (
    <CatchGroundCard aria-labelledby={titleId} as="section" ground="indigo" id="claim" padding="spacious">
      <CatchStack gap={16}>
        <CatchBandHeader ground="indigo" lead={unclaimed.claim.body} size="profile" title={headings.claim} titleId={titleId} />
        {claim.pending ? <CatchText as="p" variant="label-action">{unclaimed.claim.pending}</CatchText> : null}
        {claim.href ? (
          <CatchStack align="start">
            <CatchButton href={claim.href} label={unclaimed.claimAction} onPressed={onClaim} size="lg" />
          </CatchStack>
        ) : null}
      </CatchStack>
    </CatchGroundCard>
  );
}

/** The foot of the page: who made it, and on a claimed page the ways to make one and to report this one. */
export function OrganizerCreditsSection({credits, owner}: {credits: OrganizerPageView["credits"]; owner?: ReactNode}) {
  return (
    // Not a <footer>: the site footer is the page's one contentinfo landmark.
    <CatchStack dividerAbove gap={8}>
      <CatchText as="p" tone="secondary" variant="body-small">{credits.line}</CatchText>
      {credits.actions.length ? (
        <CatchStack align="center" direction="row" gap={16} wrap>
          {credits.actions.map((action) => <CatchButton href={action.href} key={action.href} label={action.label} recipe="text"
            tone={action.tone === "neutral" ? "neutral" : undefined} />)}
        </CatchStack>
      ) : null}
      {owner}
    </CatchStack>
  );
}
