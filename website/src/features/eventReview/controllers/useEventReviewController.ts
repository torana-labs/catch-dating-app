import {useMutation} from "@tanstack/react-query";
import {useEffect, useRef, useState} from "react";
import {
  approveEventPlan,
  openEventBooking,
  readPlace,
  saveEventDetails,
  saveOrganizerPage,
  searchPlaces,
  watchWebsiteAccountAuthState,
  type PlacePrediction,
} from "../../../shared/firebase/firebase";
import {watchEventEntry, watchEventSetup, watchManagedEvent, watchManagedOrganizer, watchOrganizerSetupDefaults} from "../../../shared/firebase/firebaseReadModels";
import {liveReadErrorCode, useLiveRead} from "../../../shared/query/useLiveRead";
import {
  meetingLocation,
  parseBooking,
  parseReviewedEvent,
  parseReviewedOrganizer,
  refusal,
  reviewEventId,
  searchArea,
  setupDefaultsHash,
  type ReviewedEvent,
  type ReviewedOrganizer,
} from "../model/eventReviewModel";
import {newId, useEventPlanController, type EventPlanController} from "./useEventPlanController";

export type EventReviewPhase = "loading" | "signedOut" | "notFound" | "failed" | "draft" | "past" | "canceled" | "published";

export interface EventReviewController {
  phase: EventReviewPhase;
  event: ReviewedEvent | null;
  organizer: ReviewedOrganizer | null;
  /** A save the listener has not shown yet; publishing waits for it. */
  settling: boolean;
  search: {results: readonly PlacePrediction[] | null; busy: boolean; failed: boolean};
  searchPlace: (query: string) => void;
  choosePlace: (place: PlacePrediction) => void;
  choosing: string | null;
  placeFailed: boolean;
  makePublic: (fields: {description: string; area: string}) => void;
  makingPublic: boolean;
  publicFailed: "verify" | "failed" | null;
  /** The rest of what one approval covers, and changing it. */
  plan: EventPlanController;
  canPublish: boolean;
  /** Approves the whole plan on screen. */
  publish: () => void;
  publishing: boolean;
  publishFailed: "changed" | "clash" | "failed" | null;
  /** Null until the published event has loaded, and for tickets sold elsewhere. */
  booking: {open: boolean; byForm: boolean} | null;
  openBooking: () => void;
  openingBooking: boolean;
  bookingFailed: "payments" | "failed" | null;
  refresh: () => void;
}

/**
 * The review page: the event a link names (?eventId=), live as an agent or a
 * teammate changes it, its whole plan (useEventPlanController), and the three
 * things only a person does here: pick the exact place, make the organizer's
 * page public, and approve the plan. Each callable checks the signed-in manager.
 */
export function useEventReviewController(): EventReviewController {
  const [eventId] = useState(() => typeof window === "undefined" ? null : reviewEventId(window.location.search));
  const [identity, setIdentity] = useState<{uid: string | null; loaded: boolean}>({uid: null, loaded: false});
  const [attempt, setAttempt] = useState(0);
  const [savedRevision, setSavedRevision] = useState(0);
  const [nowMillis, setNowMillis] = useState(() => Date.now());
  // One Google session covers a search and the place picked from it.
  const session = useRef<string | null>(null);
  useEffect(() => watchWebsiteAccountAuthState((user) => setIdentity({uid: user?.uid ?? null, loaded: true})), []);
  useEffect(() => {
    const timer = setInterval(() => setNowMillis(Date.now()), 30_000);
    return () => clearInterval(timer);
  }, []);
  const {uid} = identity;

  const eventRead = useLiveRead<ReviewedEvent | null>(uid && eventId ? `${uid}/${eventId}/${attempt}` : null,
    (onValue, onError) => watchEventSetup(eventId!, (row) => onValue(parseReviewedEvent(row)), onError));
  const event = eventRead.data ?? null;
  const organizerKey = uid && event ? `${uid}/${event.organizerId}/${attempt}` : null;
  const organizerRead = useLiveRead<ReviewedOrganizer | null>(organizerKey, (onValue, onError) =>
    watchManagedOrganizer(event!.organizerId, (row) => onValue(parseReviewedOrganizer(event!.organizerId, uid!, row)), onError));
  const defaultsRead = useLiveRead<string | null>(organizerKey, (onValue, onError) =>
    watchOrganizerSetupDefaults(event!.organizerId, (row) => onValue(setupDefaultsHash(row)), onError));
  const bookingRead = useLiveRead<{open: boolean; revision: number}>(uid && event?.published && !event.soldElsewhere ?
    `${uid}/${event.eventId}/${attempt}` : null, (onValue, onError) =>
    watchManagedEvent(event!.eventId, (row) => onValue(parseBooking(row)), onError));
  const entryRead = useLiveRead<boolean>(uid && event?.published && !event.soldElsewhere ? `${uid}/${event.eventId}/${attempt}` : null,
    (onValue, onError) => watchEventEntry(event!.eventId, (row) => onValue(typeof row?.publicFormId === "string"), onError));
  const organizer = organizerRead.data ?? null;
  const settling = event !== null && savedRevision > event.revision;

  const search = useMutation({retry: false, gcTime: 0, mutationFn: (query: string) => {
    session.current ??= newId("place");
    return searchPlaces({input: query, sessionToken: session.current, ...searchArea(event!.marketId)});
  }});
  const choose = useMutation({retry: false, gcTime: 0, mutationFn: async (picked: PlacePrediction) => {
    if (!defaultsRead.data) throw new Error("The organizer's setup defaults have not loaded.");
    const place = await readPlace({placeId: picked.placeId, ...(session.current ? {sessionToken: session.current} : {})});
    session.current = null;
    return saveEventDetails({organizerId: event!.organizerId, eventId: event!.eventId, requestId: newId("place"),
      expectedSetupRevision: event!.revision, reviewedDefaultsHash: defaultsRead.data,
      details: {venue: {mode: "set", value: meetingLocation(place, picked.mainText, event!.place?.notes ?? null)}}});
  }, onSuccess: ({setupRevision}) => {
    setSavedRevision(setupRevision);
    search.reset();
  }});
  const makePublic = useMutation({retry: false, gcTime: 0, mutationFn: async (fields: {description: string; area: string}) => {
    const {organizerId} = organizer!;
    // Going public is checked against the saved page, so the text goes first.
    await saveOrganizerPage({organizerId, fields});
    await saveOrganizerPage({organizerId, fields: {publicListingEnabled: true}});
  }});
  // One key for one plan, so pressing again finishes an approval that stopped halfway.
  const approving = useRef<{previewHash: string; key: string} | null>(null);
  const {controller: plan, previewHash, refetch} = useEventPlanController({uid, event, organizer, attempt,
    active: event !== null && organizer !== null && !event.published && !event.canceled});
  const publish = useMutation({retry: false, gcTime: 0, mutationFn: async (hash: string) => {
    if (approving.current?.previewHash !== hash) approving.current = {previewHash: hash, key: newId("approve")};
    const {status} = await approveEventPlan(approving.current.key, {organizerId: event!.organizerId, eventId: event!.eventId}, hash);
    if (status !== "applied" && status !== "replayed") throw Object.assign(new Error("Something is missing again."), {code: "aborted"});
  }, onError: (error) => {
    if (refusal(error).code === "aborted") void refetch();
  }});
  const booking = useMutation({retry: false, gcTime: 0, mutationFn: () => openEventBooking({organizerId: event!.organizerId,
    eventId: event!.eventId, requestId: newId("booking"), expectedRegistrationRevision: bookingRead.data!.revision,
    mode: event!.terms!.priceMinor === 0 ? "free" : "paid"})});

  const code = liveReadErrorCode(eventRead.error);
  const phase: EventReviewPhase = !eventId ? "notFound" :
    !identity.loaded ? "loading" :
      !uid ? "signedOut" :
        eventRead.status === "error" ? code === "permission-denied" ? "notFound" : "failed" :
          eventRead.status === "pending" ? "loading" :
            !event ? "notFound" :
              organizerRead.status === "error" || defaultsRead.status === "error" ? "failed" :
                organizerRead.status === "pending" || defaultsRead.status === "pending" ? "loading" :
                  !organizer ? "notFound" :
                    event.canceled ? "canceled" :
                      event.published ? "published" :
                        event.startTimeMillis <= nowMillis ? "past" : "draft";
  const busy = settling || choose.isPending || makePublic.isPending || publish.isPending;
  const canPublish = phase === "draft" && !busy && !publish.isSuccess && !plan.saving && plan.editing === null && previewHash !== null;
  const publishRefusal = publish.error ? refusal(publish.error) : null;
  const bookingRefusal = booking.error ? refusal(booking.error) : null;
  return {
    phase, event, organizer, settling, canPublish, plan,
    search: {results: search.data ?? null, busy: search.isPending, failed: search.isError},
    searchPlace: (query) => {
      if (event && !search.isPending) search.mutate(query);
    },
    choosePlace: (place) => {
      if (event && !busy) choose.mutate(place);
    },
    choosing: choose.isPending ? choose.variables.placeId : null,
    placeFailed: choose.isError,
    makePublic: (fields) => {
      if (organizer?.isOwner && !busy) makePublic.mutate(fields);
    },
    makingPublic: makePublic.isPending,
    publicFailed: !makePublic.error ? null :
      refusal(makePublic.error).reason === "import_verification_required" ? "verify" : "failed",
    publish: () => {
      if (canPublish) publish.mutate(previewHash!);
    },
    // Until the listener shows it.
    publishing: publish.isPending || (publish.isSuccess && phase === "draft"),
    publishFailed: !publishRefusal ? null : publishRefusal.code === "aborted" ? "changed" :
      publishRefusal.reason === "organizer_schedule_conflict" ? "clash" : "failed",
    booking: bookingRead.data && entryRead.status !== "pending" && event?.terms ?
      {open: bookingRead.data.open, byForm: entryRead.data === true} : null,
    openBooking: () => {
      if (event?.terms && bookingRead.data && !bookingRead.data.open && !booking.isPending) booking.mutate();
    },
    openingBooking: booking.isPending,
    bookingFailed: !bookingRefusal ? null : event?.terms?.priceMinor && bookingRefusal.code === "failed-precondition" ?
      "payments" : "failed",
    refresh: () => setAttempt((value) => value + 1),
  };
}
