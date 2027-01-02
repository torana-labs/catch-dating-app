import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, waitFor, within} from "storybook/test";
import {eventRuntimeCopy} from "../content/eventRuntime";
import {EventRehearsalPreview} from "../features/eventRehearsal/ui/EventRehearsalPage";
import {EventRuntimeView, type EventRuntimeController} from "../features/eventRuntime/ui/EventRuntimePage";
import type {EventRehearsalGuestBootstrap} from "../shared/firebase/firebase";
import {demoEventId, demoEventName, eventTimesMillis, viewerGuest, world} from "./fixtures/demoWorld";
import {pinClock} from "./fixtures/pinClock";

// The guest's night in the browser (P4.6) at the boards' phone width: the
// RbWebLiveJoin join frame, the RbWebLive round, the RbWebLiveReveal scores
// and the practice screens. Everything is synthetic, from the Mumbai demo world.

const viewports = {
  livePhone: {name: "Live · phone 390", styles: {width: "390px", height: "900px"}, type: "mobile"},
} as const;

const meta = {
  title: "Marketing Website/Event runtime",
  parameters: {viewport: {options: viewports}},
  globals: {viewport: {value: "livePhone", isRotated: false}},
} satisfies Meta;
export default meta;
type Story = StoryObj<typeof meta>;

const empty = () => undefined;
const asyncEmpty = async () => undefined;
const {startMillis} = eventTimesMillis(demoEventId);
const venue = world.venues.find((candidate) => candidate.id === world.events[0].venueId)!.name;
const guest = viewerGuest(demoEventId);
const minute = 60_000;
// The round sits 92 minutes into the night: round two, Mumbai food. The runtime
// clock never runs behind the wall clock, so each story pins it: the demo night is a fixed date.
const roundNow = startMillis + 92 * minute;

const plan = [
  {id: "doors", kind: "gather", offsetMinutes: 0, durationMinutes: 30, title: "Doors and teams"},
  {id: "round-1", kind: "activity", offsetMinutes: 30, durationMinutes: 40, title: "Round one"},
  {id: "mix", kind: "transition", offsetMinutes: 70, durationMinutes: 20, title: "Mix the teams"},
  {id: "round-2", kind: "activity", offsetMinutes: 90, durationMinutes: 40, title: "Mumbai food",
    description: "Write answers on your team's sheet. The host collects them at the end of the round."},
  {id: "scores", kind: "finish", offsetMinutes: 130, durationMinutes: 20, title: "Scores and goodbyes"},
] as const;

const entries = [
  ["quizzy", "Quizzy Rascals", 47],
  ["harbour", "Harbour Lights", 44],
  ["vada-pav", "Vada Pav Theory", 42],
  ["late-ones", "The Late Ones", 34],
  ["table-six", "Table Six", 31],
  ["sea-link", "Sea Link Sleepers", 28],
].map(([unitId, unitLabel, value], index) => ({
  unitId: unitId as string, unitLabel: unitLabel as string, position: index + 1, value: value as number, roundsRecorded: 2,
}));

function bootstrap(serverTimeMillis: number) {
  return {
    event: {
      eventId: demoEventId, publicRuntimeId: "preview-runtime", title: demoEventName,
      startTimeMillis: startMillis, endTimeMillis: startMillis + 150 * minute, serverTimeMillis,
      locationName: venue, checkedInCount: 28, runtimeTermsVersion: "preview",
      moduleIds: ["first_hello_check_in", "live_reveal"], interactionModel: "teamRotations",
      itinerary: [...plan], routePlan: null, livePositions: [], layout: null,
      requiredFieldIds: ["teamName"], optionalFieldIds: [], questionnaireConfig: null,
    },
    participant: {
      eventAttendeeId: null, accessStatus: "ready", attendanceStatus: "checkedIn",
      eventId: demoEventId, organizerId: world.organizer.id, requiredFieldIds: [], completedFieldIds: [],
      runtimeProfile: {
        displayName: guest.firstName, gender: null, interestedInGenders: [], relationshipGoal: null,
        dateOfBirthMillis: null, paceBand: null, skillBand: null, dietaryAndSeatingNotes: null,
        questionnaireAnswerIds: [], teamName: "Harbour Lights",
      },
    },
  } as unknown as NonNullable<EventRuntimeController["bootstrap"]>;
}

const liveState: EventRuntimeController["liveState"] = {
  assignments: [], compatibilityAnswerIds: [], feedback: null, lateArrival: null, mission: null,
  plan: {attendeePrompt: null, activeStepIndex: 3, sendsMessages: false, activeRevealRoundIndex: 0, publishedRevealRoundIndex: -1,
    publishedRotationRoundIndex: 0, revealCountdownSeconds: null, revealStartedAtMillis: null,
    revealStatus: "idle", status: "live"},
  standings: null, wingmanTargetUid: null,
};

const controller = {
  stage: "runtime", bootstrap: bootstrap(roundNow), liveState, pending: false, status: {message: "", tone: ""},
  phoneNumber: "", code: "", displayName: guest.firstName, teamName: "", recaptchaContainerId: "preview-recaptcha",
  preEventFieldId: null, preEventConsent: false, offersPreferenceProfile: false, preferenceProfileEnabled: false,
  saveAsCatchPrefill: false, sensitiveConsent: false, gender: null, interestedInGenders: [], paceBand: null,
  skillBand: null, dietaryAndSeatingNotes: "", questionnaire: {title: "", questions: []}, questionAnswers: {},
  attendeeInviteLink: null, attendeeInviteLinkLoading: false, wingmanCandidates: [], wingmanCandidatesFailed: false, wingmanTargetUid: "",
  eventEnded: false, conversationGraph: null, conversationGraphLoading: false, selectedConversationUids: [],
  firstHelloSkipped: false, skipFirstHello: empty, welcomeRating: null, structureRating: null, metNewPeopleCount: 2, safetyConcern: false, privateNote: "",
  publicRuntimeId: "preview-runtime",
  handlePhoneSubmit: (event: {preventDefault: () => void}) => event.preventDefault(),
  handleCodeSubmit: (event: {preventDefault: () => void}) => event.preventDefault(),
  handleProfileSubmit: (event: {preventDefault: () => void}) => event.preventDefault(),
  changePhone: empty, resendIn: 28, resendCode: asyncEmpty, handleRefresh: asyncEmpty, startFirstHello: asyncEmpty, completeFirstHello: asyncEmpty, shareEvent: asyncEmpty,
  retryAttendeeInviteLink: empty, saveCompatibilityAnswers: asyncEmpty, submitWingmanRequest: asyncEmpty,
  withdrawWingmanRequest: asyncEmpty, submitConversationGraph: asyncEmpty, submitFeedback: asyncEmpty,
  toggleConversationUid: empty, toggleInterest: empty, selectQuestionAnswer: empty,
  setPhoneNumber: empty, setCode: empty, setDisplayName: empty, setTeamName: empty, setPreEventConsent: empty,
  setPreferenceProfileEnabled: empty, setSaveAsCatchPrefill: empty, setSensitiveConsent: empty, setGender: empty,
  setPaceBand: empty, setSkillBand: empty, setDietaryAndSeatingNotes: empty, setWingmanTargetUid: empty,
  setWelcomeRating: empty, setStructureRating: empty, setMetNewPeopleCount: empty, setSafetyConcern: empty,
  setPrivateNote: empty,
} as unknown as EventRuntimeController;

/** Join: the tonight badge, the title, the phone number you booked with. */
export const Join: Story = {
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: ["join"]}},
  render: () => <EventRuntimeView controller={{...controller, stage: "phone", bootstrap: bootstrap(startMillis + 8 * minute),
    phoneNumber: "+91 90000 00015"}} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: eventRuntimeCopy.joinTitle(demoEventName)})).toBeVisible();
    await expect(canvas.getByText(eventRuntimeCopy.joinKicker(venue))).toBeVisible();
  },
};

/** Join, once the code is accepted: the verified phone, the team name and Join tonight. */
export const JoinTeam: Story = {
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: ["join-team"]}},
  render: () => <EventRuntimeView controller={{...controller, stage: "profile", bootstrap: bootstrap(startMillis + 8 * minute),
    phoneNumber: "+91 90000 00015", preEventFieldId: "teamName", teamName: "Harbour Lights"}} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("button", {name: eventRuntimeCopy.continueAction})).toBeVisible();
  },
};

/** The code step between the two. */
export const JoinCode: Story = {
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: ["join-code"]}},
  render: () => <EventRuntimeView controller={{...controller, stage: "otp", bootstrap: bootstrap(startMillis + 8 * minute)}} />,
};

/** No answer came: the page says so and offers another try. */
export const DidNotLoad: Story = {
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: ["failed"]}},
  render: () => <EventRuntimeView controller={{...controller, stage: "failed", bootstrap: null,
    status: {message: eventRuntimeCopy.failedBody, tone: "is-error"}}} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: eventRuntimeCopy.failedTitle})).toBeVisible();
    await expect(canvas.getByRole("button", {name: eventRuntimeCopy.failedAction})).toBeVisible();
  },
};

/** The round: the Now spotlight, the first hello, Tonight and the help button. */
export const Round: Story = {
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: ["round"]}},
  beforeEach: pinClock(roundNow),
  render: () => <EventRuntimeView controller={controller} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {name: "Mumbai food"})).toBeVisible();
    await expect(canvas.getByRole("heading", {name: eventRuntimeCopy.runOfShowTitle})).toBeVisible();
  },
};

const mission = {
  observerUid: "guest", targetUid: "rhea", targetDisplayName: "Rhea",
  targetContext: "They're checked in and here now.",
  question: "Ask Rhea: what made this event sound fun?", status: "active",
  answerOptions: [{id: "people", label: "The people"}, {id: "activity", label: "The activity"},
    {id: "venue", label: "The venue"}, {id: "friend", label: "A friend"}],
} as const;

/** The first hello once the guest asked for one: the question names the person. */
export const FirstHello: Story = {
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: ["first-hello"]}},
  beforeEach: pinClock(roundNow),
  render: () => <EventRuntimeView controller={{...controller, liveState: {...liveState,
    mission: {...mission, answerOptions: [...mission.answerOptions]}}}} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {name: mission.question})).toBeVisible();
    await expect(canvas.getByRole("button", {name: eventRuntimeCopy.firstHelloSkip})).toBeVisible();
  },
};

const arrivalNow = startMillis + 12 * minute;
const table = {
  eventId: demoEventId, organizerId: world.organizer.id, uid: "guest", moduleId: "micro_pods", label: "Table 4",
  displayTitle: "Table 4", displaySubtitle: "6 people at this table", peerUids: [], unitKind: "tables",
  source: "server_v1", createdAt: {_seconds: arrivalNow / 1000, _nanoseconds: 0},
  updatedAt: {_seconds: arrivalNow / 1000, _nanoseconds: 0},
} as EventRuntimeController["liveState"]["assignments"][number];

/** Just arrived, with a table: where to go and who with leads, and the step sits under it. */
export const YourGroup: Story = {
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: ["your-group"]}},
  beforeEach: pinClock(arrivalNow),
  render: () => {
    const base = bootstrap(arrivalNow);
    return <EventRuntimeView controller={{...controller, liveState: {...liveState, assignments: [table]},
      bootstrap: {...base, event: {...base.event, moduleIds: ["first_hello_check_in"]}}}} />;
  },
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getAllByRole("heading", {level: 2})[0]).toHaveTextContent("Table 4");
  },
};

const afterNow = startMillis + 170 * minute;

/** The event is over: thanks, the two ratings with nothing picked for them, and what this host has next. */
export const AfterTheEvent: Story = {
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: ["after"]}},
  beforeEach: pinClock(afterNow),
  render: () => {
    const base = bootstrap(afterNow);
    return <EventRuntimeView controller={{...controller, eventEnded: true,
      liveState: {...liveState, plan: {...liveState.plan!, status: "complete"}},
      conversationGraph: {eventId: demoEventId, consentMode: "optIn", prompt: eventRuntimeCopy.conversationTitle,
        candidates: [{uid: "rhea", displayName: "Rhea", assigned: true}, {uid: "dev", displayName: "Dev", assigned: false}],
        selectedUids: [], submissionStatus: "unsubmitted"},
      bootstrap: {...base, event: {...base.event, moduleIds: ["decomposed_feedback"]},
        organizerNext: {name: world.organizer.name, path: "/organizers/preview/", event: {title: "Sunday long run",
          path: "/events/preview/", startTimeMillis: startMillis + 8 * 24 * 60 * minute, timezone: "Asia/Kolkata",
          locationName: "The jetty", priceLabel: "₹300", placesLeft: 8, bookable: true}}}}} />;
  },
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {name: eventRuntimeCopy.thanks(guest.firstName)})).toBeVisible();
    await expect(canvas.queryByRole("radio", {checked: true})).toBeNull();
    await expect(canvas.getByRole("link", {name: eventRuntimeCopy.nextBook})).toBeVisible();
  },
};

/** One instant of the shared reveal, [elapsed] after a ten-second countdown began. */
const revealAt = (elapsed: number, state: string): Story => ({
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: [state]}},
  beforeEach: pinClock(roundNow),
  render: () => <EventRuntimeView controller={{...controller, liveState: {...liveState,
    plan: {...liveState.plan!, sendsMessages: false, activeRevealRoundIndex: 1, revealCountdownSeconds: 10,
      revealStartedAtMillis: roundNow - elapsed, revealStatus: "countingDown"}}}} />,
  play: async ({canvasElement}) => {
    await expect(within(canvasElement).getByRole("progressbar", {name: eventRuntimeCopy.revealMeterLabel})).toBeVisible();
    // The drawing loads after the countdown shows, which takes longer on a busy machine.
    await waitFor(() => expect(canvasElement.querySelector("[data-phase] [aria-hidden='true'] path[d]")).toBeTruthy(),
      {timeout: 10_000});
  },
});

/** Teams on their way: the countdown's art, mid-pulse. */
export const RevealCountdown: Story = revealAt(4_000, "reveal-countdown");

/** Time's up: the sunrise. */
export const RevealSunrise: Story = revealAt(10_600, "reveal-sunrise");

/** The round after round one's scores are out: the ranked rows, yours selected. */
export const RoundScores: Story = {
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: ["round-scores"]}},
  render: () => <EventRuntimeView controller={{...controller, liveState: {...liveState,
    plan: {...liveState.plan!, publishedRevealRoundIndex: 0, revealStatus: "revealed"},
    standings: {eventId: demoEventId, organizerId: world.organizer.id, unitOutcome: "score", revision: 1, latestRoundIndex: 0,
      rounds: [{roundIndex: 0, entries: entries.slice(0, 4)}], entries: entries.slice(0, 4)} as unknown as EventRuntimeController["liveState"]["standings"]}}} />,
};

/** The reveal: your place, everyone ranked, and getting the app. */
export const Reveal: Story = {
  parameters: {catchComponent: {id: "event_runtime_view", routeIds: ["event_runtime"], states: ["reveal"]}},
  render: () => <EventRuntimeView controller={{...controller, bootstrap: bootstrap(startMillis + 131 * minute), liveState: {...liveState,
    plan: {...liveState.plan!, publishedRevealRoundIndex: 1, revealStatus: "revealed", status: "complete"},
    standings: {eventId: demoEventId, organizerId: world.organizer.id, unitOutcome: "score", revision: 2, latestRoundIndex: 1,
      rounds: [{roundIndex: 1, entries}], entries} as unknown as EventRuntimeController["liveState"]["standings"]}}} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {name: eventRuntimeCopy.placeOrdinal(2)})).toBeVisible();
    await expect(canvas.getByRole("link", {name: eventRuntimeCopy.stayInTouch})).toBeVisible();
  },
};

const rehearsal: EventRehearsalGuestBootstrap = {
  slotToken: "slot_1234567890123456_token_12345678901234567890",
  practiceBanner: "Practice mode · Nothing here affects a real event",
  session: {
    title: `${demoEventName} dress rehearsal`, locationName: "Practice venue", status: "running", activeStepIndex: 3,
    virtualNowMillis: roundNow, attendeePrompt: "Ask someone which round they wanted more questions from.",
    moduleIds: ["arrival", "firstHello", "pods", "rotations", "reveal"], runtimeRevision: 8, faultId: "none",
  },
  actor: {actorId: "actor-03", displayName: guest.firstName, status: "present", guestMoment: "firstHello",
    optedOut: false, helpRequested: false, promptCompleted: false},
};

/** Practice: the same screens under the practice notice, with the guest controls. */
export const Rehearsal: Story = {
  render: () => <EventRehearsalPreview bootstrap={rehearsal} onAction={empty} onRefresh={empty} onReply={empty}
    onRequiredData={empty} pending={false} status={{message: "", tone: ""}} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByText(rehearsal.practiceBanner)).toBeVisible();
  },
};
