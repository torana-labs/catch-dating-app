// Copy for /link-unavailable/, where a link from a message leads when it can't
// be found or can't be looked up in time. The page can't tell which happened,
// so the copy allows for both.
export const linkUnavailableCopy = {
  kicker: "Link unavailable",
  title: "This link didn’t open.",
  lead: "It may have expired, or something may have gone wrong on our side. Try it again, or ask whoever sent it for a new one.",
  explore: {label: "Browse events", href: "/explore/"},
  help: {label: "Get help", href: "/help/"},
} as const;
