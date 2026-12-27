import {brand} from "@catch/brand";
import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useState} from "react";
import {
  generatedDefaultCountryIsoCode,
  generatedMarketCities,
  generatedMarketCountries,
} from "../../../shared/config/generated/marketCatalog";
import {marketCityFor, marketLabel} from "../../../shared/config/launchMarkets";
import {errorText} from "../../../shared/errors/errorText";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {
  loadFoundingOffers,
  replaceFoundingOffer,
  type FoundingOffer,
  type FoundingOffers,
} from "../api/foundingPlacesRepository";

const maxPlaces = 1000;
const minReason = 3;
export const foundingReasonMaxLength = 500;

const key = ["admin", "settings", "founding-places"] as const;

export interface FoundingPlacesDraft {
  /** Null until a city is chosen. */
  marketId: string | null;
  places: string;
  /** "2027-01-31", or "" for no end date. */
  endDate: string;
  reason: string;
}

export interface FoundingPlacesEditor {
  /** The city as it was read; null while opening one. */
  offer: FoundingOffer | null;
  draft: FoundingPlacesDraft;
  problems: Partial<Record<keyof FoundingPlacesDraft, string>>;
  saveError: string | null;
}

export interface FoundingPlacesController {
  canManage: boolean;
  loadState: "loading" | "error" | "ready";
  loadError: string | null;
  /** Open cities by name. */
  offers: FoundingOffer[];
  trialDays: number | null;
  /** Market ids of the catalog cities that are not open yet, by name. */
  unopenedCities: string[];
  editor: FoundingPlacesEditor | null;
  isSaving: boolean;
  refresh: () => void;
  startOpen: () => void;
  startChange: (offer: FoundingOffer) => void;
  setDraft: (change: Partial<FoundingPlacesDraft>) => void;
  cancel: () => void;
  save: () => Promise<boolean>;
}

/** Settings → Payments' founding places: the Admin Owner sets them per city. */
export function useFoundingPlacesController({canManage, onNotice}: {
  canManage: boolean;
  onNotice: (message: string | null) => void;
}): FoundingPlacesController {
  const client = useQueryClient();
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const query = useQuery({queryKey: key, queryFn: loadFoundingOffers,
    enabled: canManage, retry: false});
  const mutation = useMutation({mutationFn: replaceFoundingOffer});
  const [editor, setEditor] = useState<FoundingPlacesEditor | null>(null);
  const offers = [...query.data?.offers ?? []].sort((a, b) =>
    marketLabel(a.marketId).localeCompare(marketLabel(b.marketId)));
  const opened = new Set(offers.map((offer) => offer.marketId));

  const save = async (): Promise<boolean> => {
    if (!editor) return false;
    const {draft, offer} = editor;
    // Places can be taken after the sheet opened; check against the newest count.
    const taken = offers.find((entry) => entry.marketId === draft.marketId)
      ?.takenCount ?? 0;
    const checked = checkDraft(draft, offer, taken);
    if ("problems" in checked) {
      setEditor({...editor, problems: checked.problems, saveError: null});
      return false;
    }
    const operation = beginOperation();
    if (!operation) return false;
    try {
      await mutation.mutateAsync({...checked,
        expectedRevision: offer?.revision ?? 0});
      setEditor(null);
      onNotice(`Founding places in ${marketLabel(checked.marketId)} saved.`);
      await client.invalidateQueries({queryKey: key});
      return true;
    } catch (error) {
      const code = errorCode(error);
      const latest = (await query.refetch()).data?.offers
        .find((entry) => entry.marketId === checked.marketId);
      const saveError = saveErrorMessage(error, code);
      // After someone else's change the sheet starts again from their values,
      // so a second save can't undo what this person has not seen.
      setEditor(code === "aborted" && latest ?
        {offer: latest, draft: {...draftFrom(latest), reason: draft.reason},
          problems: {}, saveError} :
        {...editor, problems: {}, saveError});
      return false;
    } finally {
      endOperation(operation);
    }
  };

  return {
    canManage,
    loadState: query.isPending ? "loading" : query.data ? "ready" : "error",
    loadError: query.error ? errorText(query.error, "Founding places could not be loaded. Try again.") : null,
    offers,
    trialDays: query.data?.trialDays ?? null,
    unopenedCities: generatedMarketCities
      .filter((city) => !opened.has(city.marketId))
      .sort((a, b) => a.label.localeCompare(b.label))
      .map((city) => city.marketId),
    editor,
    isSaving: mutation.isPending,
    refresh: () => void query.refetch(),
    startOpen: () => setEditor(query.data ? newEditor(query.data) : null),
    startChange: (offer) => setEditor({offer, draft: draftFrom(offer),
      problems: {}, saveError: null}),
    setDraft: (change) => setEditor((current) => current &&
      {...current, draft: {...current.draft, ...change}, problems: {}}),
    cancel: () => setEditor(null),
    save,
  };
}

function newEditor(data: FoundingOffers): FoundingPlacesEditor {
  return {offer: null, problems: {}, saveError: null, draft: {marketId: null,
    places: String(data.defaultCap), endDate: "", reason: ""}};
}

function draftFrom(offer: FoundingOffer): FoundingPlacesDraft {
  return {marketId: offer.marketId, places: String(offer.cap),
    endDate: endDateOf(offer), reason: ""};
}

function endDateOf(offer: FoundingOffer): string {
  return offer.endsAtMillis === null ? "" :
    dateInZone(offer.endsAtMillis, foundingTimeZone(offer.marketId));
}

function checkDraft(draft: FoundingPlacesDraft, offer: FoundingOffer | null,
  taken: number): {problems: FoundingPlacesEditor["problems"]} | {
    marketId: string; cap: number; endsAtMillis: number | null; reason: string;
  } {
  const problems: FoundingPlacesEditor["problems"] = {};
  const {marketId} = draft;
  const places = draft.places.trim();
  const cap = /^\d+$/u.test(places) ? Number(places) : Number.NaN;
  const reason = draft.reason.trim();
  // An untouched date keeps its exact stored moment.
  const endsAtMillis = draft.endDate === "" || marketId === null ? null :
    offer && draft.endDate === endDateOf(offer) ? offer.endsAtMillis :
      endOfDayMillis(draft.endDate, foundingTimeZone(marketId));
  if (marketId === null) problems.marketId = "Choose a city.";
  if (!(cap >= 1 && cap <= maxPlaces)) {
    problems.places = `Enter a whole number from 1 to ${maxPlaces}.`;
  } else if (cap < taken) {
    problems.places = `${taken} ${taken === 1 ? "place is" : "places are"} ` +
      "already taken, so this can't be lower.";
  }
  if (endsAtMillis !== null && !(endsAtMillis > 0)) {
    problems.endDate = "Enter a valid date.";
  }
  if (reason.length < minReason || reason.length > foundingReasonMaxLength) {
    problems.reason =
      `Give a reason of ${minReason} to ${foundingReasonMaxLength} characters.`;
  }
  return marketId === null || Object.keys(problems).length > 0 ? {problems} :
    {marketId, cap, endsAtMillis, reason};
}

/** The time zone a city's end date is read in: its country's, from the catalog. */
export function foundingTimeZone(marketId: string): string {
  const country = marketCityFor(marketId)?.countryIsoCode ??
    generatedDefaultCountryIsoCode;
  return generatedMarketCountries.find((entry) => entry.isoCode === country)
    ?.timeZone ?? "UTC";
}

/** "2027-01-31" for an instant in a time zone. */
function dateInZone(millis: number, timeZone: string): string {
  const parts = new Intl.DateTimeFormat("en-US", {timeZone, year: "numeric",
    month: "2-digit", day: "2-digit"}).formatToParts(millis);
  const part = (type: string) =>
    parts.find((entry) => entry.type === type)?.value ?? "";
  return `${part("year")}-${part("month")}-${part("day")}`;
}

/** The last millisecond of a day in a time zone; NaN for a date that isn't one. */
export function endOfDayMillis(date: string, timeZone: string): number {
  const wallClock = Date.parse(`${date}T23:59:59.999Z`);
  if (Number.isNaN(wallClock)) return Number.NaN;
  const offsetAt = (millis: number) => {
    const parts = Object.fromEntries(new Intl.DateTimeFormat("en-US", {timeZone,
      hourCycle: "h23", year: "numeric", month: "numeric", day: "numeric",
      hour: "numeric", minute: "numeric", second: "numeric"})
      .formatToParts(millis).map(({type, value}) => [type, Number(value)]));
    return Date.UTC(parts.year!, parts.month! - 1, parts.day, parts.hour,
      parts.minute, parts.second) - Math.floor(millis / 1000) * 1000;
  };
  // Twice, so a clock change between the guess and the answer is counted.
  return wallClock - offsetAt(wallClock - offsetAt(wallClock));
}

function errorCode(error: unknown): string | null {
  const code = (error as {code?: unknown} | null)?.code;
  return typeof code === "string" ? code.replace(/^functions\//u, "") : null;
}

/** Codes where the server answered and did not save. */
const refusals = new Set(["aborted", "invalid-argument", "permission-denied",
  "unauthenticated", "not-found", "failed-precondition", "resource-exhausted"]);

function saveErrorMessage(error: unknown, code: string | null): string {
  const unsent = error instanceof Error &&
    error.name === "AdminCallableValidationError";
  const unconfirmed = `${brand.name} did not confirm the change. Try again; it can't be applied twice.`;
  return unsent || (code !== null && refusals.has(code)) ? errorText(error, unconfirmed) : unconfirmed;
}
