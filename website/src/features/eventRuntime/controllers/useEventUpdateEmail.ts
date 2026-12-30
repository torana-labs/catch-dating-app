import {useState} from "react";
import {useMutation} from "@tanstack/react-query";
import {eventUpdateEmailCopy as copy} from "../../../content/eventPhotos";
import {refreshGuestIdentity, verifyGuestEmail} from "../../../shared/firebase/firebase";

/**
 * An email for a guest who has none, so an event's messages reach them without
 * the app. The link they open proves it is theirs.
 */
export function useEventUpdateEmail(eventId: string, uid: string, known: string | null) {
  const [email, setEmail] = useState("");
  const [sentTo, setSentTo] = useState<string | null>(null);
  const [verified, setVerified] = useState(known);
  const [message, setMessage] = useState("");
  const action = useMutation({mutationFn: (run: () => Promise<void>) => run(), onMutate: () => setMessage("")});
  return {
    email, setEmail, sentTo, verified, message, pending: action.isPending,
    send: () => action.mutate(async () => {
      const address = email.trim();
      try {
        await verifyGuestEmail(uid, address, eventId, window.location.pathname);
        setSentTo(address);
      } catch {
        setMessage(copy.failed);
      }
    }),
    check: () => action.mutate(async () => {
      const found = await refreshGuestIdentity(uid).catch(() => null);
      setVerified(found);
      if (!found) setMessage(copy.notYet);
    }),
  };
}
