
export const eventRehearsalCopy = {
  practiceBanner: "Practice run · This phone plays a sample guest",
  actorBadge: (name: string, status: string) => `${name} · ${status}`,
  headMeta: (location: string, clock: string) => `${location} · Practice time ${clock}`,
  loading: "Opening the practice run…",
  loadingTitle: "Joining the practice run",
  unavailableKicker: "Practice link",
  unavailableTitle: "This practice run isn’t available",
  unavailableBody:
    "The link may have expired or been replaced. Ask the host for a new one.",
  retry: "Try again",
  liveKicker: "Practice run",
  completeKicker: "Practice run over",
  runOfShowTitle: "What happens when",
  routeTitle: "Practice route",
  itineraryOffset: (minutes: number) => `+${minutes} min`,
  routePoints: (count: number) =>
    `${count} saved route ${count === 1 ? "point" : "points"}`,
  routeMapLabel: "Practice route with the host’s sample position",
  routeMapHelp:
    "Sample position · Nobody is really there.",
  trackerRole: (role: "host" | "operator") =>
    role === "host" ? "Sample host" : "Sample route lead",
  promptTitle: "Your practice prompt",
  actionsTitle: "Try the guest controls",
  joiningTitle: "Your joining instructions",
  joiningBody: "Tell the host your plan. This reply does not check you in.",
  replySaved: (label: string) => `Reply saved: ${label}`,
  replyClosed: "Replies to this instruction are closed. Refresh for the latest update.",
  replyUncertain: "We couldn’t confirm your reply. Refresh, or send the same one again.",
  replyStale: "Reconnect and refresh before you reply.",
  requiredDataTitle: "Practice profile request",
  requiredDataBody:
    "The host asked for these details. This sends sample answers and collects nothing about you.",
  requiredDataSubmit: "Provide sample answers",
  requiredDataUncertain:
    "We couldn’t confirm these sample answers. Try again.",
  requiredDataComplete: "The host has the sample answers.",
  requiredDataClosed: "This request is no longer open.",
  /**
   * The event profile fields a Host can request, by field id
   * (contracts/shared/event_runtime_profile.schema.json RuntimeFieldId).
   * interestedInGenders holds the genders a guest would like to meet, as the
   * live event form asks it; relationshipGoal holds the profile's
   * looking-for answer.
   */
  requiredFieldLabels: {
    displayName: "Name",
    gender: "Gender",
    interestedInGenders: "Genders you'd like to meet",
    relationshipGoal: "What you're looking for",
    dateOfBirth: "Age",
    paceBand: "Running pace",
    skillBand: "Skill level",
    dietaryAndSeatingNotes: "Dietary or seating needs",
    questionnaireAnswerIds: "Event questions",
    teamName: "Team name",
  },
  refresh: "Refresh",
  actionsBody:
    "Everything here changes only this sample guest. The host sees it on their practice screen.",
  checkedIn: "Check in",
  confirmArrival: "Confirm arrival",
  optOut: "Opt out of social activities",
  optIn: "Opt back in",
  askForHelp: "Ask the host for help",
  completePrompt: "Mark prompt complete",
  actionSuccess: "The host’s practice screen has your update.",
  refreshNotice: "The practice run may have moved on. Refresh to continue.",
  waitingTitle: "Waiting for the host",
  waitingBody:
    "Keep this page open. Your controls appear when the host starts the practice run.",
  completeTitle: "The practice run has ended",
  completeBody:
    "You can close this page.",
  optedOutNotice: "This sample guest is opted out of social activities.",
  helpRequestedNotice: "The host’s practice screen shows your request for help.",
  promptCompletedNotice: "The practice prompt is complete.",
  disconnectedNotice:
    "This is a practice of a lost connection. It says nothing about whether this guest is at the event.",
  statusLabels: {
    expected: "Expected",
    present: "Present",
    late: "Late arrival",
    noShow: "No-show",
    departed: "Left early",
    returned: "Returned",
    disconnected: "Connection lost",
    walkIn: "Walk-in",
    ambiguousClaim: "The host checks who this is",
  },
  momentTitles: {
    welcome: "Welcome to the practice run",
    checkIn: "Arrive and check in",
    firstHello: "Make the first hello easy",
    assignment: "Find your practice group",
    rotation: "Move to the next round",
    pause: "The host has paused the room",
    reveal: "The reveal is beginning",
    afterglow: "Close the room thoughtfully",
    complete: "The practice run is over",
  },
  momentBodies: {
    welcome: "The host is getting the practice run ready. Nothing here reaches a real event.",
    checkIn: "Check in, so the host sees this sample guest arrive.",
    firstHello: "Follow the prompt, as a guest would on their phone.",
    assignment: "The host can now practice placing guests who are late or new.",
    rotation: "Keep this page open while the host moves the night along.",
    pause: "You keep your place. The host goes on when they’re ready.",
    reveal: "Your phone shows the reveal as it starts.",
    afterglow: "Last chance to try the guest controls before the practice run ends.",
    complete: "The host can start it again at any time.",
  },
  faultNotices: {
    latency: "Practice: the host’s actions arrive late on purpose.",
    oneShotFailure: "Practice: the host’s next action fails once. They can try it again.",
    listenerDisconnect: "Practice: this page gets no updates for a while.",
    staleRevision: "Practice: the host’s next action is out of date.",
    duplicateDelivery: "Practice: the same update arrives twice and counts once.",
    legacyFixture: "Practice: this page shows an older event setup.",
    reducedMotion: "Practice: this page moves less.",
    lowBandwidth: "Practice: updates arrive slowly, as on a weak connection.",
  },
} as const;
