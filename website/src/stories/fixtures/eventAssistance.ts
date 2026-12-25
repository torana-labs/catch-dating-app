/** Deterministic browser/test fixture; never selects a live event or credential. */
export const guestUpdateFixture = {
  status: "ready" as const, serverTime: 1_000_000, eventTitle: "Friday neighbourhood crawl",
  guestRevision: 0, intentId: "fixture-message-1", intentRevision: 1,
  instructionRevision: 1, title: "Where to join",
  text: "We’ve left the starting point. Join us at The Courtyard, 12 Market Road. We’ll be here until 8:40 pm. Look for Maya by the entrance.",
  expiresAt: 1_100_000, response: null,
  choices: [
    {choiceId: "on-my-way", label: "I’m on my way"},
    {choiceId: "not-coming", label: "I can’t make it"},
    {choiceId: "help", label: "I need help finding you"},
  ],
};
