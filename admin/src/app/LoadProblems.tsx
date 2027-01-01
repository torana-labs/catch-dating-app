import {CatchNotice} from "@catch/web-ui";
import {useQueryClient, type Query} from "@tanstack/react-query";
import {useCallback, useSyncExternalStore} from "react";

/**
 * Says when anything the open page asked for did not load, with one retry for
 * all of it. The frame shows it, so no page can pass a failed load off as an
 * empty list. A page may still explain its own failure in place.
 */
export function LoadProblems() {
  const client = useQueryClient();
  const cache = client.getQueryCache();
  const failed = useCallback(() => cache.getAll().filter(isShownAndFailed), [cache]);
  const count = useSyncExternalStore(
    useCallback((changed: () => void) => cache.subscribe(changed), [cache]),
    () => failed().length
  );
  if (!count) return null;
  return (
    <CatchNotice
      actions={[{label: "Try again", onPressed: () => failed().forEach((query) => void query.fetch().catch(() => undefined))}]}
      body="Something here may be missing or out of date."
      recipe="inline"
      title="Part of this page didn't load"
      tone="danger"
    />
  );
}

function isShownAndFailed(query: Query) {
  // A setting that is not in place yet is an answer, and its page explains it.
  const code = (query.state.error as {code?: unknown} | null)?.code;
  return query.state.status === "error" && query.isActive() && code !== "functions/failed-precondition";
}
