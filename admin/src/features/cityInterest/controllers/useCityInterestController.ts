import {useQuery} from "@tanstack/react-query";
import {errorText} from "../../../shared/errors/errorText";
import {loadCityInterest, type CityInterest} from "../api/cityInterestRepository";

export interface CityInterestController {
  data: CityInterest | null;
  loadState: "loading" | "error" | "ready";
  loadError: string | null;
}

/** Waitlist interest by city. */
export function useCityInterestController(): CityInterestController {
  const query = useQuery({queryKey: ["admin", "cityInterest"], queryFn: loadCityInterest});
  return {data: query.data ?? null,
    loadState: query.data ? "ready" : query.isError ? "error" : "loading",
    loadError: query.error ? errorText(query.error, "City interest could not be loaded. Try again.") : null};
}
