import {useEffect, useState} from "react";
import {watchWebsiteAccountAuthState} from "../../../shared/firebase/firebase";
import {
  watchHostedOrganizers,
  watchOrganizerBillingView,
  watchOrganizerBills,
  watchOrganizerComingEvents,
  watchOrganizerDrafts,
  watchPublicOrganizer,
  type HostedOrganizerRow,
} from "../../../shared/firebase/firebaseReadModels";
import {useLiveRead, type LiveRead} from "../../../shared/query/useLiveRead";
import {parseBills, trialFromView, type Bill, type TrialStatus} from "../../hostBilling/model/hostBillingModel";
import {usePaymentsStartController, type PaymentsStartController} from "../../hostStart/controllers/usePaymentsStartController";
import type {SavedDraft} from "../../hostStart/model/newEvent";
import {homeDrafts, homeEvents, linkedOrganizerId, publicPageHref, type HomeEvent} from "../model/hostHomeModel";

export type HostHomePhase = "loading" | "signedOut" | "none" | "failed" | "ready";
/** A list as it arrives; null while it loads. */
export interface HomeList {
  readonly events: readonly HomeEvent[] | null;
  readonly failed: boolean;
}

export interface HostHomeController {
  phase: HostHomePhase;
  organizers: readonly HostedOrganizerRow[];
  organizer: HostedOrganizerRow | null;
  selectOrganizer: (organizerId: string) => void;
  drafts: HomeList;
  upcoming: HomeList;
  /** Null while the page is private. */
  pageHref: string | null;
  payments: PaymentsStartController;
  /** The oldest bill to pay, and the trial; only the owner reads them. */
  billDue: Bill | null;
  trial: TrialStatus | null;
  /** Reading an event from a link saves into an account's one page. */
  canImport: boolean;
  creating: boolean;
  startCreating: () => void;
  stopCreating: () => void;
  created: SavedDraft | null;
  saved: (draft: SavedDraft) => void;
  retry: () => void;
}

const list = (read: LiveRead<HomeEvent[]>): HomeList => ({events: read.data ?? null, failed: read.status === "error"});

/** The signed-in host's organizers and, for the one on screen, what each page behind it would open on. */
export function useHostHomeController(): HostHomeController {
  const [identity, setIdentity] = useState<{uid: string | null; loaded: boolean}>({uid: null, loaded: false});
  const [chosen, setChosen] = useState<string | null>(() => typeof window === "undefined" ? null : linkedOrganizerId(window.location.search));
  const [attempt, setAttempt] = useState(0);
  const [creating, setCreating] = useState(false);
  const [created, setCreated] = useState<SavedDraft | null>(null);
  // Events that started while the page was open stay until it is opened again.
  const [openedAt] = useState(() => Date.now());
  useEffect(() => watchWebsiteAccountAuthState((user) => setIdentity({uid: user?.uid ?? null, loaded: true})), []);
  const {uid} = identity;

  const organizersRead = useLiveRead<HostedOrganizerRow[]>(uid ? `${uid}/${attempt}` : null,
    (onValue, onError) => watchHostedOrganizers(uid!, onValue, onError));
  const organizers = organizersRead.data ?? [];
  const organizer = organizers.find((item) => item.organizerId === chosen) ?? organizers[0] ?? null;
  const id = organizer?.organizerId ?? null;
  const key = uid && id ? `${uid}/${id}/${attempt}` : null;
  const ownerKey = organizer?.isOwner ? key : null;

  const drafts = useLiveRead<HomeEvent[]>(key, (onValue, onError) =>
    watchOrganizerDrafts(id!, openedAt, (rows) => onValue(homeDrafts(rows)), onError));
  const upcoming = useLiveRead<HomeEvent[]>(key, (onValue, onError) =>
    watchOrganizerComingEvents(id!, openedAt, (rows) => onValue(homeEvents(rows)), onError));
  const page = useLiveRead<string | null>(key, (onValue, onError) =>
    watchPublicOrganizer(id!, (row) => onValue(publicPageHref(row)), onError));
  const bills = useLiveRead<Bill[]>(ownerKey, (onValue, onError) =>
    watchOrganizerBills(id!, (rows) => onValue(parseBills({bills: rows})), onError));
  const billing = useLiveRead<TrialStatus | null>(ownerKey, (onValue, onError) =>
    watchOrganizerBillingView(id!, (row) => onValue(row ? trialFromView(row.trial, Date.now()) : null), onError));
  const payments = usePaymentsStartController(id);

  const phase: HostHomePhase = !identity.loaded ? "loading" : !uid ? "signedOut" :
    organizersRead.status === "error" ? "failed" : organizersRead.status === "pending" ? "loading" : organizer ? "ready" : "none";
  return {
    phase, organizers, organizer, payments,
    selectOrganizer: (organizerId) => {
      setChosen(organizerId);
      setCreating(false);
      setCreated(null);
    },
    drafts: list(drafts), upcoming: list(upcoming),
    pageHref: page.data ?? null,
    // Newest first, so the last one still to pay is the oldest.
    billDue: bills.data?.filter((bill) => bill.status === "sent" && bill.paymentUrl).at(-1) ?? null,
    trial: billing.data ?? null,
    canImport: organizer?.isOwner === true && organizers.length === 1,
    creating, created,
    startCreating: () => {
      setCreated(null);
      setCreating(true);
    },
    stopCreating: () => setCreating(false),
    saved: (draft) => {
      setCreating(false);
      setCreated(draft);
    },
    retry: () => setAttempt((value) => value + 1),
  };
}
