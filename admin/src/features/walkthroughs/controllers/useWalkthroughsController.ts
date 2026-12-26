import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useState} from "react";
import {
  listWalkthroughs, saveWalkthroughHours, updateWalkthrough, type WalkthroughBooking, type WalkthroughHours,
} from "../../../shared/api/walkthroughsApi";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {adminQueryKeys} from "../../../shared/query/queryKeys";
import {addDays, indiaDate} from "../model/walkthroughHours";

export type WalkthroughsView = "upcoming" | "past";

/** The longest range the server reads at once. Hosts book at most 28 days ahead. */
const rangeDays = 60;

function messageOf(error: unknown): string {
  const message = typeof error === "object" && error !== null ? (error as {message?: unknown}).message : null;
  return typeof message === "string" && message ? message : "Nothing was saved. Try again.";
}

const refusalCode = (error: unknown) => (error as {code?: unknown} | null)?.code;

/** Booked walkthroughs from today on or before today, the one that is open, and the hours hosts can pick from. */
export function useWalkthroughsController({selectedId, onSelect, onError, onNotice}: {
  selectedId: string | null;
  onSelect: (bookingId: string | null) => void;
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
}) {
  const queryClient = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const [view, setView] = useState<WalkthroughsView>("upcoming");
  const today = indiaDate(Date.now());
  const fromDate = view === "upcoming" ? today : addDays(today, -rangeDays);
  const list = useQuery({
    queryKey: adminQueryKeys.walkthroughs.list(`${view}:${fromDate}`),
    queryFn: () => listWalkthroughs({fromDate, days: rangeDays}),
  });
  const update = useMutation({mutationFn: updateWalkthrough});
  const saveHours = useMutation({mutationFn: saveWalkthroughHours});
  const all = list.data?.bookings ?? [];
  const bookings = view === "upcoming" ? all.filter((booking) => booking.status === "booked") : [...all].reverse();
  // A booking is also an Inbox item, so both reload.
  const refresh = () => [adminQueryKeys.walkthroughs.all(), adminQueryKeys.inbox()]
    .forEach((queryKey) => void queryClient.invalidateQueries({queryKey}));

  /** Runs one change at a time and says why it was refused, or returns null when it was saved. */
  const run = async (action: () => Promise<unknown>): Promise<string | null> => {
    const operation = beginOperation();
    if (!operation) return "Something else is still being saved. Try again in a moment.";
    onError(null);
    try {
      await action();
      return null;
    } catch (error) {
      return refusalCode(error) === "functions/aborted" ?
        "Someone else changed the hours. Close this and open it again to start from theirs." : messageOf(error);
    } finally {
      endOperation(operation);
      refresh();
    }
  };
  const settle = async (booking: WalkthroughBooking, action: "confirm" | "cancel", note: string) => {
    const problem = await run(() => update.mutateAsync({bookingId: booking.bookingId, action, ...(note ? {note} : {})}));
    if (problem) {
      onError(problem);
      return;
    }
    const who = booking.name ?? "The host";
    onNotice(action === "confirm" ? `${who} is confirmed for ${booking.slot.label}.` :
      `Cancelled. ${who} isn't told, so message them on WhatsApp.`);
    if (action === "cancel") onSelect(null);
  };
  return {
    view, setView, list, bookings,
    hours: list.data?.calendar.settings ?? null,
    /** What a save must name, so it can't replace hours nobody here has seen. */
    revision: list.data?.availability?.revision ?? 0,
    openSlotCount: list.data?.openSlotCount ?? 0,
    selected: all.find((booking) => booking.bookingId === selectedId) ?? null,
    confirm: (booking: WalkthroughBooking, note: string) => void settle(booking, "confirm", note),
    cancel: (booking: WalkthroughBooking, note: string) => void settle(booking, "cancel", note),
    /** Null once saved, or why it wasn't. */
    saveHours: async (settings: WalkthroughHours, expectedRevision: number) => {
      const problem = await run(() => saveHours.mutateAsync({settings, expectedRevision}));
      if (!problem) onNotice(settings.enabled ? "Hours saved. The website offers them now." : "Booking is off. Nobody can book a walkthrough.");
      return problem;
    },
    isSaving: update.isPending || saveHours.isPending,
  };
}

export type WalkthroughsController = ReturnType<typeof useWalkthroughsController>;
