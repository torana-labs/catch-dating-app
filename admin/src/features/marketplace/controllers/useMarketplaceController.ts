import {useQuery} from "@tanstack/react-query";
import {useState} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {
  loadMarketplace,
  type Marketplace,
  type MarketplaceRange,
} from "../api/marketplaceRepository";

export interface MarketplaceController {
  rangeDays: MarketplaceRange;
  marketId: string | null;
  includeTest: boolean;
  data: Marketplace | null;
  loadState: "loading" | "error" | "ready";
  /** The server's own reason, when it gave one. */
  loadError: string | null;
  retry: () => void;
  setRangeDays: (range: MarketplaceRange) => void;
  setMarketId: (marketId: string | null) => void;
  toggleTests: () => void;
}

/** The Marketplace for a range and city. */
export function useMarketplaceController(): MarketplaceController {
  const [rangeDays, setRangeDays] = useState<MarketplaceRange>(30);
  const [marketId, setMarketId] = useState<string | null>(null);
  const [includeTest, setIncludeTest] = useState(false);
  const query = useQuery({queryKey: ["admin", "marketplace", rangeDays,
    marketId ?? "all", includeTest], queryFn: () => loadMarketplace(rangeDays, marketId, includeTest)});
  return {rangeDays, marketId, includeTest, data: query.data ?? null,
    loadState: query.data ? "ready" : query.isError ? "error" : "loading",
    loadError: query.error ? errorText(query.error, "") || null : null,
    retry: () => void query.refetch(),
    setRangeDays, setMarketId, toggleTests: () => setIncludeTest((current) => !current)};
}
