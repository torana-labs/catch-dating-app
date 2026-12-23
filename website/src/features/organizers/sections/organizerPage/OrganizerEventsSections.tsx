import {
  CatchGrid,
  CatchIndexRow,
  CatchPhotoTile,
  CatchSection,
  CatchStack,
} from "@catch/web-ui";
import {organizerPageCopy as copy} from "../../../../content/organizerPage";
import type {OrganizerPageController} from "../../useOrganizerPageController";

/** The dates after the next one, a row each. The row opens the event, or the page that sells it. */
export function OrganizerEventsSection({controller}: {controller: OrganizerPageController}) {
  const rows = controller.view.events.rows.slice(1);
  if (!rows.length) return null;
  return (
    <CatchStack gap={0} id="events">
      <CatchSection title="More dates">
        {rows.map((row) => (
          <CatchIndexRow
            chevron
            date={{day: row.date.month, date: row.date.day, format: row.format}}
            density="regular"
            href={row.href}
            key={row.key}
            onTap={() => controller.openEvent(row)}
            subtitle={[`${row.date.weekday}, ${row.detail}`, row.source === "external" ? `on ${row.sourceLabel}` : null].filter(Boolean).join(" · ")}
            title={row.title}
            value={row.note === copy.full || row.note === copy.waitlist ? row.note : row.price}
            wrap
          />
        ))}
      </CatchSection>
    </CatchStack>
  );
}

/** What it's like: their photos after the cover, then past events' photos. */
export function OrganizerMomentsSection({controller}: {controller: OrganizerPageController}) {
  const {moments} = controller.view;
  if (!moments.tiles.length) return null;
  return (
    <CatchSection dividers="none" title={moments.title}>
      <CatchGrid columns={moments.tiles.length < 3 ? 2 : moments.tiles.length % 4 === 0 ? 4 : 3} compactColumns={2}>
        {moments.tiles.map((tile) => (
          <CatchPhotoTile caption={tile.caption} ground={tile.ground} imageAlt={tile.imageAlt} imageUrl={tile.imageUrl} key={tile.key}
            title={tile.title} />
        ))}
      </CatchGrid>
    </CatchSection>
  );
}
