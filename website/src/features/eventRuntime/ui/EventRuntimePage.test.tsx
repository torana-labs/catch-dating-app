import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {MemoryRouter, Route, Routes} from "react-router";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";

const runtimeController = vi.hoisted(() => ({value: null as any}));

vi.mock("../controllers/useEventRuntimeController", () => ({
  useEventRuntimeController: () => runtimeController.value,
}));

import {
  eventRuntimeCopy,
  eventRuntimeSocialMissionCopy,
} from "../../../content/eventRuntime";
import {EventRuntimePage} from "./EventRuntimePage";

function controller() {
  return new Proxy({
    attendeeInviteLink: null,
    uid: null,
    attendeeInviteLinkLoading: false,
    bootstrap: {
      event: {
        endTimeMillis: Date.now() - 1_000,
        eventId: "event-1",
        checkedInCount: 18,
        locationName: "The Courtyard",
        moduleIds: [],
        serverTimeMillis: Date.now(),
        startTimeMillis: Date.now() - 3_600_000,
        title: "Courtyard Social",
      },
      participant: {
        attendanceStatus: "checkedIn",
        eventId: "event-1",
      },
    },
    conversationGraph: {
      candidates: [
        {assigned: true, displayName: "Rhea", uid: "guest-2"},
        {assigned: false, displayName: "Mina", uid: "guest-3"},
      ],
      consentMode: "optIn",
      eventId: "event-1",
      prompt: "Who were your tablemates?",
      selectedUids: [],
      submissionStatus: "unsubmitted",
    },
    conversationGraphLoading: false,
    eventEnded: true,
    liveState: {
      assignments: [],
      compatibilityAnswerIds: [],
      feedback: null,
      lateArrival: null,
      mission: null,
      plan: null,
      standings: null,
      wingmanTargetUid: null,
    },
    pending: false,
    questionnaire: {questions: [], title: ""},
    selectedConversationUids: [],
    stage: "runtime",
    status: {message: "", tone: ""},
    requestHostHelp: vi.fn(),
    submitConversationGraph: vi.fn(),
    toggleConversationUid: vi.fn(),
  }, {
    get: (target, key) => key in target ?
      target[key as keyof typeof target] : vi.fn(),
  });
}

describe("EventRuntimePage conversation graph", () => {
  beforeEach(() => {
    runtimeController.value = controller();
  });

  afterEach(() => {
    cleanup();
    vi.useRealTimers();
  });

  it("renders one private roster-chip mechanism with server-owned format copy", () => {
    render(
      <MemoryRouter initialEntries={["/join/runtime-1"]}>
        <Routes>
          <Route path="/join/:publicRuntimeId" element={<EventRuntimePage />} />
        </Routes>
      </MemoryRouter>
    );

    expect(screen.getByRole("heading", {
      name: "Who were your tablemates?",
    })).toBeTruthy();
    const assignedChip = screen.getByRole("button", {
      name: `Rhea · ${eventRuntimeCopy.conversationSuggested}`,
    });
    fireEvent.click(assignedChip);
    expect(runtimeController.value.toggleConversationUid)
      .toHaveBeenCalledWith("guest-2");

    fireEvent.click(screen.getByRole("button", {
      name: eventRuntimeCopy.conversationSave,
    }));
    expect(runtimeController.value.submitConversationGraph)
      .toHaveBeenCalledWith();
    expect(screen.getByText(eventRuntimeCopy.conversationPrivacy))
      .toBeTruthy();
  });

  it("offers another try when the page didn't load, and doesn't blame the link", () => {
    Object.assign(runtimeController.value, {bootstrap: null, stage: "failed",
      status: {message: eventRuntimeCopy.failedBody, tone: "is-error"}, retryLoad: vi.fn()});
    render(
      <MemoryRouter initialEntries={["/join/runtime-1"]}>
        <Routes>
          <Route path="/join/:publicRuntimeId" element={<EventRuntimePage />} />
        </Routes>
      </MemoryRouter>
    );

    expect(screen.getByRole("heading", {name: eventRuntimeCopy.failedTitle})).toBeTruthy();
    expect(screen.getAllByText(eventRuntimeCopy.failedBody)).toHaveLength(1);
    expect(screen.queryByText(eventRuntimeCopy.unavailableTitle)).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: eventRuntimeCopy.failedAction}));
    expect(runtimeController.value.retryLoad).toHaveBeenCalledOnce();
  });

  it("asks the host for help from the live screen and keeps help and safety apart", () => {
    render(
      <MemoryRouter initialEntries={["/join/runtime-1"]}>
        <Routes>
          <Route path="/join/:publicRuntimeId" element={<EventRuntimePage />} />
        </Routes>
      </MemoryRouter>
    );

    fireEvent.click(screen.getByRole("button", {name: eventRuntimeCopy.hostHelpAction}));
    expect(runtimeController.value.requestHostHelp).toHaveBeenCalledTimes(1);
    expect(screen.getByRole("link", {name: eventRuntimeCopy.safetyAction})
      .getAttribute("href")).toBe("/help/");
  });

  it("renders the same server-clocked reveal midpoint and arrival count", () => {
    vi.useFakeTimers();
    vi.setSystemTime(1_786_703_405_000);
    runtimeController.value = controller();
    runtimeController.value.bootstrap.event.moduleIds = ["live_reveal"];
    runtimeController.value.liveState.plan = {
      attendeePrompt: null,
      activeStepIndex: 0,
      sendsMessages: false, activeRevealRoundIndex: 2,
      publishedRevealRoundIndex: -1,
      publishedRotationRoundIndex: -1,
      revealCountdownSeconds: 10,
      revealStartedAtMillis: 1_786_703_400_000,
      revealStatus: "countingDown",
      status: "live",
    };

    const {container} = render(
      <MemoryRouter initialEntries={["/join/runtime-1"]}>
        <Routes>
          <Route path="/join/:publicRuntimeId" element={<EventRuntimePage />} />
        </Routes>
      </MemoryRouter>
    );

    expect(container.querySelector("[data-phase='anticipation']")).toBeTruthy();
    expect(screen.getByRole("progressbar", {
      name: eventRuntimeCopy.revealMeterLabel,
    }).getAttribute("aria-valuenow")).toBe("50");
    expect(container.querySelector("[data-phase='anticipation'] [aria-hidden='true']:empty"))
      .toBeTruthy();
    expect(screen.getByText(eventRuntimeCopy.checkedInCount(18)))
      .toBeTruthy();
  });

  it("finds a player's own row where points add up by player", () => {
    const base = controller();
    const scoreEntry = (unitId: string, unitLabel: string, position: number, value: number) =>
      ({position, roundsRecorded: 1, unitId, unitLabel, value});
    const entries = [scoreEntry("player_a", "Asha", 1, 11), scoreEntry("player_b", "Bela", 2, 7)];
    runtimeController.value = new Proxy({
      bootstrap: {
        ...base.bootstrap,
        participant: {...base.bootstrap.participant, runtimeProfile: {displayName: "Bela"}},
      },
      liveState: {
        ...base.liveState,
        plan: {publishedRevealRoundIndex: 0, revealStatus: "revealed", status: "complete"},
        standings: {rounds: [{entries, roundIndex: 0}], unitOutcome: "score"},
      },
    }, {get: (target, key) => key in target ? target[key as keyof typeof target] : base[key as keyof typeof base]});

    render(<EventRuntimePage />);

    expect(screen.getByText(eventRuntimeCopy.placeScore("Bela", 7))).toBeTruthy();
    expect(screen.getByText(eventRuntimeCopy.yourRow("Bela"))).toBeTruthy();
    expect(screen.queryByText(eventRuntimeCopy.yourRow("Asha"))).toBeNull();
  });

  it("renders authored movement, pace groups, and a private route schematic", () => {
    const now = Date.now();
    runtimeController.value = controller();
    runtimeController.value.eventEnded = false;
    runtimeController.value.bootstrap.event.startTimeMillis = now - 3_600_000;
    runtimeController.value.bootstrap.event.serverTimeMillis = now;
    runtimeController.value.bootstrap.event.itinerary = [{
      id: "next-stop",
      kind: "stop",
      offsetMinutes: 90,
      title: "Water regroup",
    }];
    runtimeController.value.bootstrap.event.routePlan = {
      version: 2,
      movementMode: "run",
      routeShape: "loop",
      groupStrategy: "paceGroups",
      stopCadence: "hostedStops",
      stopKinds: ["water"],
      roleKinds: ["routeLead", "sweep"],
      path: [
        {latitude: 19.1, longitude: 72.8},
        {latitude: 19.2, longitude: 72.9},
      ],
      paceGroups: [{
        id: "social",
        label: "Social",
        targetPaceSecondsPerKm: 450,
        sortOrder: 0,
      }],
    };
    runtimeController.value.bootstrap.event.livePositions = [{
      role: "host",
      latitude: 19.15,
      longitude: 72.85,
      accuracyMeters: 8,
      headingDegrees: 90,
      recordedAtMillis: now,
      staleAtMillis: now + 120_000,
    }];

    render(
      <MemoryRouter initialEntries={["/join/runtime-1"]}>
        <Routes>
          <Route path="/join/:publicRuntimeId" element={<EventRuntimePage />} />
        </Routes>
      </MemoryRouter>
    );

    expect(screen.getByRole("heading", {
      name: eventRuntimeCopy.runOfShowTitle,
    })).toBeTruthy();
    expect(screen.getByText("Water regroup")).toBeTruthy();
    expect(screen.getByText("Social")).toBeTruthy();
    expect(screen.getByText("7:30/km")).toBeTruthy();
    expect(screen.getByRole("img", {
      name: eventRuntimeCopy.movingGroupMapLabel,
    })).toBeTruthy();
    expect(screen.getByText(
      eventRuntimeCopy.nextPublishedStop("Water regroup")
    )).toBeTruthy();
  });

  it("gives an approved late arrival scheduled guidance before venue check-in", () => {
    const now = Date.now();
    runtimeController.value = controller();
    runtimeController.value.stage = "venue";
    runtimeController.value.bootstrap.participant.attendanceStatus = "registered";
    runtimeController.value.bootstrap.event.startTimeMillis = now - 3_600_000;
    runtimeController.value.bootstrap.event.serverTimeMillis = now;
    runtimeController.value.bootstrap.event.itinerary = [{
      id: "next-stop",
      kind: "stop",
      offsetMinutes: 90,
      title: "Water regroup",
      location: {
        name: "North gate",
        latitude: 19.16,
        longitude: 72.86,
      },
    }];
    runtimeController.value.bootstrap.event.routePlan = {
      version: 2,
      movementMode: "run",
      routeShape: "loop",
      groupStrategy: "together",
      stopCadence: "hostedStops",
      stopKinds: ["water"],
      roleKinds: ["routeLead", "sweep"],
      path: [
        {latitude: 19.1, longitude: 72.8},
        {latitude: 19.2, longitude: 72.9},
      ],
    };
    runtimeController.value.bootstrap.event.livePositions = [];

    render(
      <MemoryRouter initialEntries={["/join/runtime-1"]}>
        <Routes>
          <Route path="/join/:publicRuntimeId" element={<EventRuntimePage />} />
        </Routes>
      </MemoryRouter>
    );

    expect(screen.getByRole("heading", {
      name: eventRuntimeCopy.venueTitle,
    })).toBeTruthy();
    expect(screen.getByText(eventRuntimeCopy.movingGroupScheduledBody))
      .toBeTruthy();
    expect(screen.getByText(
      eventRuntimeCopy.nextPublishedStop("Water regroup")
    )).toBeTruthy();
    expect(screen.queryByRole("heading", {name: eventRuntimeCopy.shareTitle}))
      .toBeNull();
  });

  it("renders the disclosure level selected by the live run-of-show", () => {
    runtimeController.value.bootstrap.event.moduleIds = ["social_missions"];
    runtimeController.value.bootstrap.event.interactionModel = "pacePods";
    runtimeController.value.liveState.plan = {
      attendeePrompt: null,
      activeStepIndex: 1,
      sendsMessages: false, activeRevealRoundIndex: 0,
      publishedRevealRoundIndex: -1,
      publishedRotationRoundIndex: -1,
      revealCountdownSeconds: null,
      revealStartedAtMillis: null,
      revealStatus: "idle",
      status: "live",
    };

    render(
      <MemoryRouter initialEntries={["/join/runtime-1"]}>
        <Routes>
          <Route path="/join/:publicRuntimeId" element={<EventRuntimePage />} />
        </Routes>
      </MemoryRouter>
    );

    expect(screen.getByRole("heading", {
      name: eventRuntimeSocialMissionCopy.titles.personal,
    })).toBeTruthy();
    expect(screen.getByText(eventRuntimeSocialMissionCopy.prompts[
      "shared.personal"
    ])).toBeTruthy();
  });

  const show = () => render(<EventRuntimePage />);
  const firstHello = {
    targetDisplayName: "Rhea", targetContext: "They are checked in.", status: "active",
    question: "Ask Rhea: what made this event sound fun?",
    answerOptions: [{id: "people", label: "The people"}, {id: "venue", label: "The venue"}],
  };

  it("leads the first hello with the question that names the person, and lets a guest skip it", () => {
    runtimeController.value.eventEnded = false;
    runtimeController.value.firstHelloSkipped = false;
    for (const action of ["startFirstHello", "completeFirstHello", "skipFirstHello"]) runtimeController.value[action] = vi.fn();
    runtimeController.value.bootstrap.event.moduleIds = ["first_hello_check_in"];
    const start = show();
    fireEvent.click(screen.getByRole("button", {name: eventRuntimeCopy.firstHelloStart}));
    expect(runtimeController.value.startFirstHello).toHaveBeenCalledOnce();
    start.unmount();

    runtimeController.value.liveState.mission = firstHello;
    const named = show();
    expect(screen.getByRole("heading", {level: 2, name: eventRuntimeCopy.firstHelloFind("Rhea")})).toBeTruthy();
    expect(screen.getByRole("heading", {name: firstHello.question})).toBeTruthy();
    fireEvent.click(screen.getByRole("radio", {name: "The venue"}));
    expect(runtimeController.value.completeFirstHello).toHaveBeenCalledWith("venue");
    fireEvent.click(screen.getByRole("button", {name: eventRuntimeCopy.firstHelloSkip}));
    expect(runtimeController.value.skipFirstHello).toHaveBeenCalledOnce();
    named.unmount();

    // Once answered it is a tile again. An older question doesn't name the person.
    runtimeController.value.liveState.mission = {...firstHello, status: "completed", question: "Ask them: what brought you?"};
    const older = show();
    expect(screen.getByRole("heading", {name: "Meet Rhea. Ask them: what brought you?"})).toBeTruthy();
    older.unmount();

    runtimeController.value.firstHelloSkipped = true;
    show();
    expect(screen.queryByText(eventRuntimeCopy.helloKicker)).toBeNull();
  });

  it("leads with the guest's group while it is new, and keeps a group behind the reveal hidden", () => {
    const now = Date.now();
    const event = runtimeController.value.bootstrap.event;
    runtimeController.value.eventEnded = false;
    event.endTimeMillis = now + 3_600_000;
    event.itinerary = [
      {id: "doors", kind: "gather", offsetMinutes: 0, title: "Doors"},
      {id: "main", kind: "activity", offsetMinutes: 30, title: "Main course", location: {name: "Long room"}},
    ];
    const group = (minutesAgo: number) => [{moduleId: "micro_pods", label: "Table 4", displayTitle: "Table 4",
      displaySubtitle: "6 people at this table", updatedAt: {seconds: (now - minutesAgo * 60_000) / 1000, nanoseconds: 0}}];
    const lead = () => {
      const view = show();
      const title = screen.getAllByRole("heading", {level: 2})[0]!.textContent;
      const text = view.container.textContent;
      view.unmount();
      return {title, text};
    };

    runtimeController.value.liveState.assignments = group(5);
    expect(lead().title).toBe("Table 4");
    expect(lead().text).toContain("Long room · ");
    expect(lead().text).toContain("Main course");
    runtimeController.value.liveState.assignments = group(45);
    expect(lead().title).toBe("Main course");
    // Still at the door: where to go is the question, however long ago the table was set.
    event.startTimeMillis = now - 60_000;
    expect(lead().title).toBe("Table 4");
    event.moduleIds = ["live_reveal"];
    expect(lead().title).toBe("Doors");
    event.moduleIds = [];
    // A plan of several rotations names no one group.
    runtimeController.value.liveState.assignments = [{...group(5)[0], groupRotationSlots: [{roundIndex: 0}]}];
    expect(lead().title).toBe("Doors");
  });

  it("shows the moving group only for an event that moves", () => {
    runtimeController.value.eventEnded = false;
    runtimeController.value.bootstrap.event.itinerary = [
      {id: "scores", kind: "finish", offsetMinutes: 90, title: "Scores and goodbyes"}];
    show();
    expect(screen.getByText("Scores and goodbyes")).toBeTruthy();
    expect(screen.queryByText(eventRuntimeCopy.movingGroupTitle)).toBeNull();
  });

  it("thanks the guest, asks for a rating first, and offers the host's next event", () => {
    runtimeController.value.bootstrap.event.moduleIds = ["decomposed_feedback", "first_hello_check_in"];
    runtimeController.value.bootstrap.participant.runtimeProfile = {displayName: "Asha"};
    runtimeController.value.welcomeRating = null;
    runtimeController.value.structureRating = null;
    runtimeController.value.metNewPeopleCount = 2;
    runtimeController.value.privateNote = "";
    const next = {title: "Steady 5K", path: "/events/steady/", startTimeMillis: Date.parse("2027-01-03T01:00:00Z"),
      timezone: "Asia/Kolkata", locationName: "The jetty", priceLabel: "₹300", placesLeft: 8, bookable: true};
    runtimeController.value.bootstrap.organizerNext = {name: "Lantern Lane", path: "/organizers/lantern/", event: next};
    const view = show();
    const headings = screen.getAllByRole("heading", {level: 2}).map((heading) => heading.textContent);
    expect(headings).toEqual([eventRuntimeCopy.thanks("Asha"), eventRuntimeCopy.feedbackEvent("Courtyard Social"),
      eventRuntimeCopy.nextFrom("Lantern Lane"), "Who were your tablemates?"]);
    expect(screen.queryByRole("radio", {checked: true})).toBeNull();
    expect(screen.getByText(/Sun 3 Jan, 6:30 AM · The jetty/u)).toBeTruthy();
    expect(screen.getByText("₹300 · 8 places left")).toBeTruthy();
    expect(screen.getByRole("link", {name: eventRuntimeCopy.nextBook}).getAttribute("href")).toBe("/events/steady/");
    expect(screen.getByRole("link", {name: eventRuntimeCopy.stayInTouch}).getAttribute("href")).toBe("/app/");
    view.unmount();

    runtimeController.value.bootstrap.organizerNext.event = {...next, placesLeft: 0, bookable: false};
    const full = show();
    expect(screen.getByRole("link", {name: eventRuntimeCopy.nextSee})).toBeTruthy();
    full.unmount();
    runtimeController.value.bootstrap.organizerNext.event = null;
    show();
    expect(screen.getByRole("link", {name: /Lantern Lane/u}).getAttribute("href")).toBe("/organizers/lantern/");
  });
});
