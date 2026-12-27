import {useQuery} from "@tanstack/react-query";
import {useState} from "react";
import {invokeHostBillingCallable} from "../../../shared/firebase/firebase";
import {
  chargesRequest,
  parseMessageCharges,
  recentDates,
  type ChargeDates,
  type ChargePeriod,
  type MessageCharges,
} from "../model/messageChargesModel";

export interface MessageChargesController {
  period: ChargePeriod;
  selectPeriod: (period: ChargePeriod) => void;
  dates: ChargeDates;
  setDates: (dates: ChargeDates) => void;
  /** invalidDates: the chosen dates are not a range, so nothing was asked. */
  state: "loading" | "invalidDates" | "failed" | "ready";
  charges: MessageCharges | null;
  retry: () => void;
}

/** The chosen organizer's message charges, for the period its owner picks. */
export function useMessageCharges(uid: string | null, organizerId: string | null): MessageChargesController {
  const [period, selectPeriod] = useState<ChargePeriod>("current");
  const [dates, setDates] = useState<ChargeDates>(() => recentDates(Date.now()));
  const request = organizerId ? chargesRequest(organizerId, period, dates) : null;
  const query = useQuery({queryKey: ["host-message-charges", uid, request], enabled: Boolean(uid && request),
    retry: false, staleTime: 60_000, gcTime: 60_000, queryFn: async () => {
      const charges = parseMessageCharges(await invokeHostBillingCallable("getOrganizerMessageCharges", {...request}));
      if (!charges) throw new Error("Unreadable message charges.");
      return charges;
    }});
  return {
    period, selectPeriod, dates, setDates,
    state: organizerId && !request ? "invalidDates" : query.isFetching && !query.data ? "loading" :
      query.isError ? "failed" : query.data ? "ready" : "loading",
    charges: query.data ?? null,
    retry: () => void query.refetch(),
  };
}
