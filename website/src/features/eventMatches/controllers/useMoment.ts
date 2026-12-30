import {useEffect, useState} from "react";

/** The time, kept fresh enough for whole minutes. */
export function useNow(everyMillis = 10_000): number {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    const timer = window.setInterval(() => setNow(Date.now()), everyMillis);
    return () => window.clearInterval(timer);
  }, [everyMillis]);
  return now;
}

/** When this device lost its connection, or null while it has one. */
export function useOfflineSince(): number | null {
  const [since, setSince] = useState<number | null>(() => navigator.onLine ? null : Date.now());
  useEffect(() => {
    const lost = () => setSince((earlier) => earlier ?? Date.now());
    const back = () => setSince(null);
    window.addEventListener("offline", lost);
    window.addEventListener("online", back);
    return () => {
      window.removeEventListener("offline", lost);
      window.removeEventListener("online", back);
    };
  }, []);
  return since;
}
