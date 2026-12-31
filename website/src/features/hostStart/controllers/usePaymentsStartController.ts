import {useMutation, useQuery} from "@tanstack/react-query";
import {useState} from "react";
import type {HostPaymentsState} from "../model/hostStartClient";
import {useHostStartClient} from "../model/hostStartClientContext";

/**
 * Starting an organizer's Razorpay approval. Razorpay's sign-in opens in a new
 * tab so the page stays where it is; a browser that keeps the tab closed
 * leaves the link to press.
 */
export function usePaymentsStartController(organizerId: string | null) {
  const client = useHostStartClient();
  const [link, setLink] = useState<string | null>(null);
  const [opened, setOpened] = useState(false);
  const status = useQuery({queryKey: ["host-payments", organizerId], enabled: organizerId !== null, retry: false, gcTime: 0,
    // The host comes back from Razorpay's tab to this one.
    refetchOnWindowFocus: "always", queryFn: () => client.payments(organizerId!)});
  const starting = useMutation({retry: false, gcTime: 0, mutationFn: async (tab: Window | null) => {
    try {
      const url = await client.connectPayments(organizerId!);
      if (tab && !tab.closed) {
        tab.location.replace(url);
        return null;
      }
      return url;
    } catch (error) {
      tab?.close();
      throw error;
    }
  }, onSuccess: (url) => {
    setLink(url);
    setOpened(url === null);
  }});
  return {
    /** Null while it is being read, and when the reader may not see it. */
    state: (status.data ?? null) as HostPaymentsState | null,
    loading: organizerId !== null && status.isPending,
    /** The sign-in link the browser didn't open by itself. */
    link, opened,
    connecting: starting.isPending,
    failed: starting.isError,
    connect: () => {
      if (!organizerId || starting.isPending) return;
      // Opened during the press, or the browser takes it for a pop-up.
      const tab = window.open("", "_blank");
      if (tab) tab.opener = null;
      starting.mutate(tab);
    },
  };
}
export type PaymentsStartController = ReturnType<typeof usePaymentsStartController>;
