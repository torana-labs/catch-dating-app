import {useRef, useState} from "react";
import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {eventPhotosCopy as copy} from "../../../content/eventPhotos";
import {
  addEventPhoto,
  listEventPhotos,
  removeEventPhoto,
  reportEventPhoto,
  type EventPhoto,
  type EventPhotoAlbum,
} from "../../../shared/firebase/firebase";
import {websiteQueryKeys} from "../../../shared/query/queryKeys";
import {useOfflineSince} from "../../../shared/moment/useMoment";
import {newPhotoId, preparePhoto} from "../model/preparePhoto";

/** One photo on its way. Trying again keeps its id, so it can't be added twice. */
interface Upload {
  id: string;
  file: File;
  state: "adding" | "failed" | "refused";
}

/** An event's photos for one guest: the album, the photos on their way, and removing or reporting one. */
export function useEventPhotos(eventId: string, uid: string) {
  const cache = useQueryClient();
  const key = websiteQueryKeys.eventPhotos.album(eventId, uid);
  const [uploads, setUploads] = useState<Upload[]>([]);
  const [message, setMessage] = useState("");
  const line = useRef(Promise.resolve());
  const online = useOfflineSince() === null;
  const read = useQuery<EventPhotoAlbum>({
    queryKey: key, queryFn: () => listEventPhotos(eventId), retry: 1, networkMode: "always",
    // The image links run out, and others add photos meanwhile.
    refetchInterval: ({state}) => state.data && state.data.access !== "none" ?
      Math.max(60_000, state.data.urlsExpireAtMillis - Date.now() - 60_000) : false,
  });
  const album = read.data ?? null;
  const mine = album?.photos.filter((photo) => photo.mine).length ?? 0;
  const waiting = uploads.filter(({state}) => state === "adding").length;
  const left = Math.max(0, (album?.maxPhotos ?? 0) - mine - waiting);
  const change = (next: (photos: EventPhoto[]) => EventPhoto[]) =>
    cache.setQueryData<EventPhotoAlbum>(key, (now) => now && {...now, photos: next(now.photos)});
  const without = (photoId: string) => change((photos) => photos.filter((photo) => photo.photoId !== photoId));
  const mark = (ids: readonly string[], state: Upload["state"]) =>
    setUploads((now) => now.map((upload) => ids.includes(upload.id) ? {...upload, state} : upload));

  const send = async ({id, file}: Upload) => {
    try {
      const added = await addEventPhoto(eventId, uid, id, await preparePhoto(file));
      change((photos) => [{...added, mine: true}, ...photos.filter((photo) => photo.photoId !== id)]);
      setUploads((now) => now.filter((upload) => upload.id !== id));
    } catch (error) {
      mark([id], refusedPhoto(error) ? "refused" : "failed");
    }
  };
  // One at a time, so a phone on event Wi-Fi finishes some of them.
  const queue = (batch: Upload[]) => {
    for (const upload of batch) line.current = line.current.then(() => send(upload));
  };

  const review = useMutation({
    mutationFn: (action: () => Promise<string>) => action(),
    onMutate: () => setMessage(""),
    onSuccess: setMessage,
    onError: () => setMessage(copy.actionFailed),
  });

  return {
    album, online, uploads, message,
    status: album ? "ready" as const : read.isError ? "failed" as const : "loading" as const,
    canAdd: album?.access === "guest" && album.canAdd === true && left > 0,
    isFull: album?.access === "guest" && album.canAdd === true && left === 0,
    busy: review.isPending,
    retry: () => void read.refetch(),
    add: (files: readonly File[]) => {
      const batch = files.slice(0, left).map((file) => ({id: newPhotoId(), file, state: "adding" as const}));
      setUploads((now) => [...now, ...batch]);
      queue(batch);
    },
    retryUploads: () => {
      const failed = uploads.filter(({state}) => state === "failed");
      mark(failed.map(({id}) => id), "adding");
      queue(failed);
    },
    dismissRefused: () => setUploads((now) => now.filter(({state}) => state !== "refused")),
    remove: (photoId: string) => review.mutateAsync(async () => {
      await removeEventPhoto(eventId, photoId);
      without(photoId);
      return "";
    }),
    report: (photoId: string, reason: string) => review.mutateAsync(async () => {
      const {hidden} = await reportEventPhoto(eventId, photoId, reason);
      if (hidden) without(photoId);
      return hidden ? copy.reportedHidden : copy.reported;
    }),
  };
}

export type EventPhotosController = ReturnType<typeof useEventPhotos>;

/** Whether the check turned a photo down for what it shows, so sending it again can't work. */
function refusedPhoto(error: unknown): boolean {
  const details = (error as {details?: {reason?: unknown}} | null)?.details;
  return details?.reason === "photo_refused";
}
