import {
  CatchIndexRow,
  CatchPhotoTile,
  CatchSection,
  CatchStack,
} from "@catch/web-ui";
import {organizerPageCopy as copy} from "../../../../../content/organizerPage";
import {organizerPageHeadings as headings} from "../../../../../shared/pages/generated/publicPageLayout";
import type {OrganizerPageView} from "../../../model/organizerPageView";
import type {OrganizerPageController} from "../../../controllers/useOrganizerPageController";

/** The dates after the next one, a row each. The row opens the event, or the page that sells it. */
export function OrganizerEventsSection({controller}: {controller: OrganizerPageController}) {
  return (
    <CatchStack gap={0} id="events">
      <CatchSection title={headings.moreDates}>
        {controller.view.moreDates.map((row) => (
          <CatchIndexRow
            badge={row.womenLed ? {label: copy.labels.womenLed, tone: "brand"} : undefined}
            chevron
            date={{day: row.date.month, date: row.date.day, format: row.format}}
            density="regular"
            href={row.href}
            key={row.key}
            onTap={() => controller.openEvent(row)}
            subtitle={[`${row.date.weekday}, ${row.detail}`, row.soldOn ? copy.soldOn(row.soldOn) : null].filter(Boolean).join(" · ")}
            title={row.title}
            value={row.status ?? row.price}
            wrap
          />
        ))}
      </CatchSection>
    </CatchStack>
  );
}

/** What it's like: their photos after the cover, then past events' photos. */
export function OrganizerPhotosSection({photos}: {photos: OrganizerPageView["photos"]}) {
  return (
    <CatchSection dividers="none" title={headings.photos}>
      <CatchStack columns={photos.length < 3 ? 2 : photos.length % 4 === 0 ? 4 : 3} compactColumns={2}>
        {photos.map((photo) => <CatchPhotoTile caption={photo.caption} ground="ink" imageAlt={photo.imageAlt} imageUrl={photo.imageUrl}
          key={photo.key} title={photo.title} />)}
      </CatchStack>
    </CatchSection>
  );
}
