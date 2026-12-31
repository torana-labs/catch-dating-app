
export const eventAssistanceCopy = {
  kicker: "Your event",
  eventKicker: "Your event · {event}",
  loadingTitle: "Getting your update", loading: "Checking the latest instructions…",
  unavailableTitle: "This update is unavailable",
  unavailableBody: "Open the latest link in your event message. It may have expired or no longer apply to you.",
  networkTitle: "We couldn’t load your update",
  networkBody: "Check your connection and try again.",
  refresh: "Refresh update", replyHeading: "Let us know",
  saved: "Response recorded", current: "Latest instructions",
  refreshRecorded: "Refresh to check for newer instructions.",
  stale: "These instructions need a refresh before you reply.",
  uncertain: "We couldn’t confirm your reply. Refresh to check, or try the same response again.",
  changed: "The update changed. Review the current instructions before replying.",
  /** What happened, as the page's title; closed says the rest. */
  closedTitle: {
    expired: "This update has expired",
    eventClosed: "These instructions have ended",
    guestUnavailable: "This update isn’t for your booking",
    noInstructions: "Nothing to do right now",
    alreadyJoined: "You’re checked in",
  },
  closed: {
    expired: "Open the latest message for current instructions.",
    eventClosed: "These instructions no longer apply to this event.",
    guestUnavailable: "This update is no longer available for your booking.",
    noInstructions: "There are no current instructions for this update.",
    alreadyJoined: "You don’t need to reply to these joining instructions.",
  },
} as const;
