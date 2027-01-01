import {
  CatchAdaptiveSheet,
  CatchButton,
  CatchErrorState,
  CatchFilePickerButton,
  CatchHeroImage,
  CatchIndexRow,
  CatchNotice,
  CatchPhotoTile,
  CatchRail,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {useState} from "react";
import {eventPhotosCopy as copy} from "../../../content/eventPhotos";
import {useEventPhotos, type EventPhotosController} from "../controllers/useEventPhotos";

/** The photos a host and their guests shared, for a guest who checked in. */
export function EventPhotos({eventId, uid}: {eventId: string; uid: string}) {
  return <EventPhotosView controller={useEventPhotos(eventId, uid)} />;
}

export function EventPhotosView({controller}: {controller: EventPhotosController}) {
  const {album, uploads} = controller;
  const [open, setOpen] = useState<string | null>(null);
  if (controller.status === "failed") {
    return <CatchErrorState message={copy.failedBody} mode="inline" onRetry={controller.retry} retryLabel={copy.retry}
      title={copy.failedTitle} />;
  }
  // Most events have no photos, so nothing shows until there is something to do.
  if (!album || album.access === "none" ||
    (!album.photos.length && !uploads.length && !controller.canAdd && !controller.isFull)) return null;
  const {photos} = album;
  const adding = uploads.filter(({state}) => state === "adding").length;
  const failed = uploads.filter(({state}) => state === "failed").length;
  const refused = uploads.filter(({state}) => state === "refused").length;
  const guests = album.guestPhotos === true;
  const note = controller.isFull ? copy.full : guests ? copy.note : copy.fromHostNote;
  return (
    <>
      <CatchSection dividers="none" title={guests ? copy.title : copy.fromHostTitle}>
        <CatchStack gap={12}>
          {photos.length ? (
            <CatchRail itemWidth={132} label={guests ? copy.title : copy.fromHostTitle} wrap="never">
              {photos.map((photo, index) => {
                const waiting = photo.status !== "held" ? undefined : album.access === "host" ? copy.heldForHost : copy.waiting;
                const label = copy.photoLabel(index + 1, photos.length);
                return (
                  <CatchPhotoTile caption={waiting} ground="ink" imageUrl={photo.thumbnailUrl} key={photo.photoId}
                    onPress={() => setOpen(photo.photoId)} semanticLabel={waiting ? `${label}. ${waiting}` : label} />
                );
              })}
            </CatchRail>
          ) : adding ? null : <CatchText tone="secondary" variant="body">{copy.empty}</CatchText>}
          {adding ? <CatchIndexRow density="regular" icon="addPhoto" subtitle={copy.addingBody} title={copy.adding(adding)} /> : null}
          {failed ? (
            <CatchIndexRow action={{label: copy.retry, onPressed: controller.online ? controller.retryUploads : undefined}} density="regular"
              icon="addPhoto" iconTone="danger" title={copy.uploadFailed(failed)} wrap />
          ) : null}
          {refused ? (
            <CatchIndexRow action={{label: copy.dismiss, onPressed: () => controller.dismissRefused()}} density="regular" icon="addPhoto"
              iconTone="danger" title={copy.refused(refused)} wrap />
          ) : null}
          {controller.canAdd ? (
            <CatchStack align="start">
              <CatchFilePickerButton accept="image/*" label={copy.add} multiple
                onChanged={controller.online ? (_, files) => controller.add(files) : null} />
            </CatchStack>
          ) : null}
          <CatchText tone="secondary" variant="body-small">{controller.canAdd && !controller.online ? copy.offline : note}</CatchText>
          {controller.message && !open ? <CatchNotice body={controller.message} recipe="inline" tone="event" /> : null}
        </CatchStack>
      </CatchSection>
      <PhotoSheet controller={controller} onClose={() => setOpen(null)} photoId={open} />
    </>
  );
}

/** One photo, whole, with what this guest can do about it. */
function PhotoSheet({controller, photoId, onClose}: {controller: EventPhotosController; photoId: string | null; onClose: () => void}) {
  const [step, setStep] = useState<"photo" | "remove" | "report">("photo");
  const photos = controller.album?.photos ?? [];
  const index = photos.findIndex((photo) => photo.photoId === photoId);
  const photo = photos[index];
  const close = () => {
    setStep("photo");
    onClose();
  };
  const run = (action: Promise<unknown>) => void action.then(close, () => undefined);
  const title = step === "remove" ? copy.removeTitle : step === "report" ? copy.reportTitle : copy.photoLabel(index + 1, photos.length);
  const pending = controller.busy;
  return (
    <CatchAdaptiveSheet closeLabel={copy.close} onClose={close} open={photo !== undefined} title={title} wide="dialog">
      {photo === undefined ? null : (
        <CatchStack gap={16}>
          {step === "report" ? (
            <>
              <CatchText tone="secondary" variant="body">{copy.reportBody}</CatchText>
              <CatchStack gap={8}>
                {copy.reasons.map(({code, label}) => (
                  <CatchButton fill key={code} label={label} onPressed={pending ? null : () => run(controller.report(photo.photoId, code))}
                    variant="secondary" />
                ))}
              </CatchStack>
              <CatchButton fill label={copy.back} onPressed={() => setStep("photo")} variant="quiet" />
            </>
          ) : (
            <>
              <CatchHeroImage aspect={photo.width / photo.height} imageUrl={photo.displayUrl} semanticLabel={title} showScrim={false} />
              {step === "remove" ? (
                <>
                  <CatchText tone="secondary" variant="body">{copy.removeBody}</CatchText>
                  <CatchButton fill label={copy.remove} onPressed={() => run(controller.remove(photo.photoId))}
                    status={pending ? "loading" : "idle"} variant="danger" />
                  <CatchButton fill label={copy.keep} onPressed={() => setStep("photo")} variant="quiet" />
                </>
              ) : (
                <>
                  {photo.status === "held" && photo.mine ? <CatchText tone="secondary" variant="body">{copy.heldMine}</CatchText> : null}
                  {photo.mine || controller.album?.access === "host" ?
                    <CatchButton fill label={copy.remove} onPressed={() => setStep("remove")} variant="secondary" /> :
                    <CatchButton fill label={copy.report} onPressed={() => setStep("report")} variant="secondary" />}
                </>
              )}
            </>
          )}
          {controller.message ? <CatchText role="status" tone="danger" variant="body-small">{controller.message}</CatchText> : null}
        </CatchStack>
      )}
    </CatchAdaptiveSheet>
  );
}
