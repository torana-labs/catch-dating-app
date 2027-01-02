import {CatchBandHeader, CatchButton, CatchIndexRow, CatchSection, CatchStack, CatchSurface, CatchText} from "@catch/web-ui";
import {weddingsDetailOrder, weddingsDetailPages, weddingsPagesCopy as copy, type WeddingsDetailPageId} from "@content/weddingsPages";
import {weddingSamplePath} from "@content/weddingsSample";

/** The weddings pages that go further, beside the open sample wedding. `current` leaves out the page it is on. */
export function WeddingsMorePages({current}: {current?: WeddingsDetailPageId}) {
  return (
    <CatchSurface aria-labelledby="weddings-more-title" as="section" block="band" id="more">
      <CatchStack align="start" collapseBelow="expanded" direction="row" equal gap={48}>
        <CatchStack gap={16}>
          <CatchBandHeader kicker={copy.moreKicker} kickerTone="info" size="profile" title={copy.moreTitle} titleId="weddings-more-title" />
          <CatchSection dividers="between">
            {weddingsDetailOrder.filter((id) => id !== current).map((id) => {
              const page = weddingsDetailPages[id];
              return <CatchIndexRow chevron density="regular" href={page.path} icon={page.icon} key={id} subtitle={page.summary} title={page.name} wrap />;
            })}
          </CatchSection>
        </CatchStack>
        <CatchSurface block="spotlight" color="dinner">
          <CatchStack gap={16}>
            <CatchBandHeader kicker={copy.sampleKicker} lead={copy.sampleBody} level={3} size="profile" title={copy.sampleTitle} />
            <CatchStack align="start"><CatchButton href={weddingSamplePath} label={copy.sampleAction} trailingIcon="forward" /></CatchStack>
          </CatchStack>
        </CatchSurface>
      </CatchStack>
    </CatchSurface>
  );
}
