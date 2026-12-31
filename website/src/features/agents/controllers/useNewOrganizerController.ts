import {useMutation} from "@tanstack/react-query";
import {useEffect, useRef, useState} from "react";
import {websiteCities} from "../../../content/markets";
import {
  createTryItAction,
  createTryItCommandClient,
  type TryItAction,
  type TryItProblem,
  type TryItResponse,
} from "../../../shared/api/tryItCommands";

export type NewOrganizerProblem = "rateLimited" | "city" | "severalOrganizers" | "failed";

export interface NewOrganizerController {
  name: string;
  setName: (name: string) => void;
  cityId: string | null;
  setCity: (cityId: string | null) => void;
  missing: {name: boolean; city: boolean};
  /** What will be set up, once reviewed; null while the form is open. */
  summary: TryItResponse<"workspace.ensure">["summary"] | null;
  busy: boolean;
  problem: NewOrganizerProblem | null;
  review: () => void;
  back: () => void;
  create: () => void;
}

/** The cities an organizer can be set up in, which workspace.ensure checks again. */
export const newOrganizerCities = websiteCities.filter((city) => city.hostCreatable);

const problemFor: Partial<Record<TryItProblem, NewOrganizerProblem>> = {
  rate_limited: "rateLimited", market_not_open: "city", multiple_organizers: "severalOrganizers",
};

class NewOrganizerError extends Error {
  constructor(readonly problem: NewOrganizerProblem) {
    super(problem);
  }
}

const client = createTryItCommandClient();

/**
 * An organizer for a member who manages none: the workspace.ensure command
 * the website's try-it tools and the Host app run (private until published,
 * and removed if nobody uses it). It previews, shows the command's own
 * summary, and creates once the member agrees; onCreated then reads the
 * agent's request again, which now has an organizer to choose.
 */
export function useNewOrganizerController(uid: string | null, onCreated: () => void): NewOrganizerController {
  const [name, setName] = useState("");
  const [cityId, setCity] = useState<string | null>(newOrganizerCities.length === 1 ? newOrganizerCities[0].id : null);
  const [tried, setTried] = useState(false);
  // One key for this organizer, so a retried create never makes a second.
  const action = useRef<TryItAction<"workspace.ensure"> | null>(null);
  const input = {organizerName: name.trim(), marketId: cityId ?? ""};
  const run = async (previewHash: string | null) => {
    action.current ??= createTryItAction(client, "workspace.ensure");
    const reply = previewHash === null ? await action.current.preview(input) : await action.current.apply(input, previewHash);
    if (reply.ok) return reply.response;
    if (reply.problem === "key_reused") action.current.restart();
    throw new NewOrganizerError(problemFor[reply.problem] ?? "failed");
  };
  const preview = useMutation({retry: false, gcTime: 0, mutationFn: () => run(null)});
  const create = useMutation({retry: false, gcTime: 0, mutationFn: (previewHash: string) => run(previewHash), onSuccess: onCreated});
  const {reset: resetPreview} = preview;
  const {reset: resetCreate} = create;
  // Another account starts over: neither the name nor the key carries across.
  useEffect(() => {
    setName("");
    setTried(false);
    action.current = null;
    resetPreview();
    resetCreate();
  }, [uid, resetPreview, resetCreate]);

  const error = create.error ?? preview.error;
  const busy = preview.isPending || create.isPending || create.isSuccess;
  return {
    name, setName, cityId, setCity, busy,
    missing: {name: tried && !input.organizerName, city: tried && !cityId},
    summary: preview.data?.summary ?? null,
    problem: !error ? null : error instanceof NewOrganizerError ? error.problem : "failed",
    review: () => {
      setTried(true);
      if (input.organizerName && cityId && !busy) preview.mutate();
    },
    back: () => {
      // The words may change now, so the next review is a new request.
      action.current = null;
      preview.reset();
      create.reset();
    },
    create: () => {
      if (preview.data && !busy) create.mutate(preview.data.previewHash);
    },
  };
}
