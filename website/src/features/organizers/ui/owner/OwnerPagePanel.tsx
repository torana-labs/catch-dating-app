import {CatchButton, CatchCheckboxInput, CatchField, CatchIndexRow, CatchPhotoTile, CatchSection, CatchStack, CatchText} from "@catch/web-ui";
import {ownerViewCopy} from "../../../../content/ownerView";
import {ownerDayLabel, renderOwnerNotice} from "./OwnerInsightsPanel";
import type {OwnerViewController} from "../../controllers/useOwnerViewController";

const copy = ownerViewCopy.page;
const notesCopy = ownerViewCopy.notes;

/**
 * The page's short notes, then About (the owner, through updateOrganizer) and the photo order (owner and
 * editors, through manageOrganizerOwnerPage). Uploads and removals stay in
 * Catch Host, where storage clean-up lives.
 */
export function OwnerPagePanel({controller}: {controller: OwnerViewController}) {
  const {about, notice, photos, can} = controller;
  const ownNotice = notice?.what === "about" || notice?.what === "photos";
  return (
    <CatchStack gap={24}>
      {can("links") ? <OwnerNotes controller={controller} /> : null}
      {can("about") ? (
        <CatchSection dividers="none" title={copy.aboutTitle}>
          <CatchStack gap={12}>
            <CatchField maxLength={2000} maxLines={null} minLines={5} onChanged={about.change} recipe="input"
              title={copy.aboutField} value={about.text} />
            <CatchStack align="start">
              <CatchButton label={copy.aboutSave} onPressed={about.dirty ? about.save : null}
                status={about.busy ? "loading" : "idle"} />
            </CatchStack>
          </CatchStack>
        </CatchSection>
      ) : null}
      {can("photos") ? (
        <CatchSection dividers="none" note={photos.items.length ? copy.photosNote : undefined} title={copy.photosTitle}>
          <CatchStack gap={12}>
            {photos.items.length ? (
              <CatchStack columns={3} compactColumns={2}>
                {photos.items.map((photo, index) => (
                  <CatchStack gap={6} key={photo.id}>
                    <CatchPhotoTile imageAlt={copy.photoAlt(index + 1)} imageUrl={photo.thumbnailUrl ?? photo.url}
                      title={copy.photoAlt(index + 1)} />
                    {index > 0 ? (
                      <CatchButton label={copy.makeCover(index + 1)} onPressed={photos.busy ? null : () => photos.makeCover(photo.id)}
                        size="sm" variant="secondary" />
                    ) : null}
                  </CatchStack>
                ))}
              </CatchStack>
            ) : <CatchText as="p" tone="secondary" variant="body-small">{copy.photosEmpty}</CatchText>}
            <CatchText as="p" tone="secondary" variant="body-small">{copy.photosInHost}</CatchText>
          </CatchStack>
        </CatchSection>
      ) : null}
      {ownNotice ? renderOwnerNotice({controller, failed: notice.what === "photos" ? copy.photosFailed : copy.aboutFailed,
        panel: "page", saved: notice.what === "photos" ? copy.photosSaved : copy.aboutSaved}) : null}
    </CatchStack>
  );
}

/** Notes: write one, then pin, unpin or remove what is on the page. Whoever keeps the links keeps the notes. */
function OwnerNotes({controller}: {controller: OwnerViewController}) {
  const {notes, notice} = controller;
  const added = notice?.what === "note";
  return (
    <CatchSection dividers="between" note={notesCopy.note} title={notesCopy.title}>
      {notes.full ? <CatchText as="p" tone="secondary" variant="body-small">{notesCopy.full}</CatchText> : (
        <CatchStack gap={12}>
          <CatchField maxLength={500} maxLines={null} minLines={2} onChanged={notes.change} recipe="input"
            title={notesCopy.field} value={notes.text} />
          <CatchCheckboxInput label={notesCopy.pinned} onChanged={notes.changePinned} value={notes.pinned} />
          <CatchStack align="start">
            <CatchButton label={notesCopy.add} onPressed={notes.text.trim() ? notes.add : null}
              status={notes.busy ? "loading" : "idle"} />
          </CatchStack>
        </CatchStack>
      )}
      {added || notice?.what === "noteChange" ? renderOwnerNotice({controller, panel: "page",
        failed: added ? notesCopy.addFailed : notesCopy.changeFailed, saved: added ? notesCopy.added : notesCopy.changed}) : null}
      {notes.items.map((note) => (
        <CatchIndexRow
          density="roomy"
          footer={(
            <CatchStack direction="row" gap={8}>
              <CatchButton label={note.pinned ? notesCopy.unpin : notesCopy.pin} size="sm" variant="secondary"
                onPressed={notes.changing ? null : () => notes.pin(note.id, !note.pinned)} />
              <CatchButton label={notesCopy.remove} onPressed={notes.changing ? null : () => notes.remove(note.id)} size="sm"
                variant="quiet" />
            </CatchStack>
          )}
          key={note.id}
          meta={[ownerDayLabel(note.createdAt.slice(0, 10)), note.pinned ? notesCopy.pinnedStatus : null].filter(Boolean).join(" · ")}
          title={note.text}
          wrap
        />
      ))}
    </CatchSection>
  );
}
