/**
 * Fetches a host, product or pricing page while its link is being pressed or
 * pointed at, so the click does not start from nothing. The browser keeps the
 * page for that one click only (Speculation Rules), so these pages stay
 * uncached and their founding places stay current; it runs none of its code
 * until it opens. Browsers without the API ignore the script and open the
 * link as before.
 */
export const nextPageRules = {
  prefetch: [{
    source: "document",
    where: {and: [
      {href_matches: ["/host/*", "/product/*", "/pricing/"]},
      // A sign-in or a private link opens these; they are never fetched ahead.
      {not: {href_matches: ["/host/home/*", "/host/drafts/*", "/host/billing/*", "/host/agents/*", "/host/events/*"]}},
    ]},
    eagerness: "moderate",
  }],
} as const;

export function NextPageHints() {
  return <script dangerouslySetInnerHTML={{__html: JSON.stringify(nextPageRules)}} type="speculationrules" />;
}
