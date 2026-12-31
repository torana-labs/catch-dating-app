import {useCallback, useEffect, useRef, useState} from "react";
import {randomId} from "@catch/web-config/randomId";
import {errorText} from "../../../shared/errors/errorText";
import {deliver, readPendingSends, storePendingSends, wasRefused, withPendingSend, type PendingSend} from "../model/pendingSends";

type Draft = Parameters<typeof withPendingSend>[1];
const RETRY_MILLIS = 20_000;

/**
 * Scores and marks go to this device first, then to the server. Without a
 * connection they wait here and send by themselves, also after a reload.
 */
export function usePendingSends(eventId: string, uid: string | null, failed: string) {
  const [state, setState] = useState<{owner: string; sends: PendingSend[]}>({owner: "", sends: []});
  const [busy, setBusy] = useState(false);
  const [problem, setProblem] = useState("");
  const owner = uid ? `${eventId}/${uid}` : "";
  const latest = useRef<{owner: string; sends: PendingSend[]}>(state);
  const running = useRef(false);

  const save = useCallback((sends: PendingSend[]) => {
    if (!uid) return;
    storePendingSends(eventId, uid, sends);
    latest.current = {owner, sends};
    setState(latest.current);
  }, [eventId, owner, uid]);

  const flush = useCallback(async () => {
    if (!uid || running.current) return;
    running.current = true;
    setBusy(true);
    try {
      for (let next = latest.current.sends[0]; next && latest.current.owner === owner; next = latest.current.sends[0]) {
        const sending = next;
        try {
          await deliver(sending);
        } catch (error) {
          if (!wasRefused(error)) return;
          if (latest.current.owner === owner) setProblem(errorText(error, failed));
        }
        if (latest.current.owner !== owner) return;
        // A newer one for the same match may have taken its place meanwhile.
        save(latest.current.sends.filter(({id}) => id !== sending.id));
      }
    } finally {
      running.current = false;
      setBusy(false);
    }
  }, [failed, owner, save, uid]);

  useEffect(() => {
    if (!uid) return;
    latest.current = {owner, sends: readPendingSends(eventId, uid)};
    setState(latest.current);
    setProblem("");
    const retry = () => void flush();
    retry();
    window.addEventListener("online", retry);
    const timer = window.setInterval(() => {
      if (latest.current.sends.length) retry();
    }, RETRY_MILLIS);
    return () => {
      window.removeEventListener("online", retry);
      window.clearInterval(timer);
    };
  }, [eventId, flush, owner, uid]);

  const send = useCallback((draft: Draft) => {
    setProblem("");
    save(withPendingSend(latest.current.sends, draft, randomId()));
    void flush();
  }, [flush, save]);

  return {sends: state.owner === owner ? state.sends : [], busy, problem, send};
}
