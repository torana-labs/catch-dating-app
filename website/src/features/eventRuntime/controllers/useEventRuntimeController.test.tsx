import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, renderHook, waitFor} from "@testing-library/react";
import type {PropsWithChildren} from "react";
import {beforeEach, describe, expect, it, vi} from "vitest";

const runtime = vi.hoisted(() => ({
  user: null as null | {uid: string},
  /** What the server says about the live event, sent to the page. */
  says: (_live: Record<string, unknown>): void => undefined,
}));
const getEventRuntimeBootstrap = vi.hoisted(() => vi.fn());
const fetchEventRuntimeWingmanCandidates = vi.hoisted(() => vi.fn());
const getEventSuccessConversationGraph = vi.hoisted(() => vi.fn());
const submitEventSuccessConversationGraph = vi.hoisted(() => vi.fn());
const checkInEventRuntime = vi.hoisted(() => vi.fn());
const heartbeatEventRuntimePresence = vi.hoisted(() => vi.fn());
const createEventRuntimeAttendeeInviteLink = vi.hoisted(() => vi.fn());
const recordEventRuntimeShareIntent = vi.hoisted(() => vi.fn());
const requestEventRuntimeHostHelp = vi.hoisted(() => vi.fn());
const watchEventRuntimeAuthState = vi.hoisted(() => vi.fn(
  (callback: (user: typeof runtime.user) => void) => {
    callback(runtime.user);
    return vi.fn();
  }
));
const watchEventRuntimeLiveState = vi.hoisted(() => vi.fn(
  async (_context: unknown, onValue: typeof runtime.says) => {
    runtime.says = onValue;
    return vi.fn();
  }
));

const saveEventRuntimeFeedback = vi.hoisted(() => vi.fn());
const startEventRuntimeFirstHello = vi.hoisted(() => vi.fn());
const beginPhone = vi.hoisted(() => vi.fn());
vi.mock("../../../shared/firebase/firebase", () => ({
  beginPublicEventPhoneVerification: beginPhone,
  checkInEventRuntime,
  claimEventRuntimeAccess: vi.fn(),
  completeEventRuntimeFirstHello: vi.fn(),
  createEventRuntimeAttendeeInviteLink,
  fetchEventRuntimeWingmanCandidates,
  getEventRuntimeBootstrap,
  getEventSuccessConversationGraph,
  heartbeatEventRuntimePresence,
  recordEventInviteLinkOpen: vi.fn(),
  recordEventRuntimeShareIntent,
  requestEventRuntimeHostHelp,
  saveEventRuntimeCompatibilityAnswers: vi.fn(),
  saveEventRuntimeFeedback,
  startEventRuntimeFirstHello,
  submitEventRuntimeProfile: vi.fn(),
  submitEventSuccessConversationGraph,
  submitEventRuntimeWingmanRequest: vi.fn(),
  watchEventRuntimeAuthState,
  watchEventRuntimeLiveState,
  withdrawEventRuntimeWingmanRequest: vi.fn(),
}));

import {eventRuntimeCopy} from "../../../content/eventRuntime";
import {useEventRuntimeController} from "./useEventRuntimeController";

function wrapper() {
  const client = new QueryClient({defaultOptions: {mutations: {retry: false}}});
  return function Wrapper({children}: PropsWithChildren) {
    return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  };
}

function bootstrap(participant: unknown = null) {
  return {
    event: {
      eventId: "event-1",
      publicRuntimeId: "runtime_123456789012345678901234",
      title: "Courtyard Social",
      startTimeMillis: 1,
      endTimeMillis: Date.now() + 3_600_000,
      locationName: "The Courtyard",
      checkedInCount: 0,
      runtimeTermsVersion: "event-runtime-v1",
      moduleIds: [],
      requiredFieldIds: ["displayName"],
      optionalFieldIds: [],
      questionnaireConfig: null,
    },
    participant,
  };
}

describe("useEventRuntimeController", () => {
  beforeEach(() => {
    vi.clearAllMocks();
    runtime.user = null;
    getEventRuntimeBootstrap.mockResolvedValue(bootstrap());
    checkInEventRuntime.mockResolvedValue({
      status: "checkedIn",
      alreadyCheckedIn: false,
    });
    createEventRuntimeAttendeeInviteLink.mockResolvedValue({
      eventId: "event-1",
      inviteLinkId: "invite-1",
      inviteToken: "v2_invite-1_secret",
      label: "Shared by a guest",
      source: "runtime_web",
    });
    recordEventRuntimeShareIntent.mockResolvedValue({recorded: true});
    heartbeatEventRuntimePresence.mockResolvedValue({
      presenceState: "present",
      serverTimeMillis: 1,
      heartbeatIntervalSeconds: 30,
      presentWindowSeconds: 90,
      likelyDepartedAfterSeconds: 300,
    });
    getEventSuccessConversationGraph.mockResolvedValue({
      eventId: "event-1",
      consentMode: "optIn",
      prompt: "Who were your teammates?",
      candidates: [
        {uid: "guest-2", displayName: "Rhea", assigned: true},
        {uid: "guest-3", displayName: "Mina", assigned: false},
      ],
      selectedUids: [],
      submissionStatus: "unsubmitted",
    });
    submitEventSuccessConversationGraph.mockResolvedValue({
      saved: true,
      status: "submitted",
      conversationCount: 1,
    });
  });

  it("opens phone verification for an anonymous guest", async () => {
    const {result} = renderHook(
      () => useEventRuntimeController("runtime_123456789012345678901234"),
      {wrapper: wrapper()}
    );
    await waitFor(() => expect(result.current.stage).toBe("phone"));
    expect(result.current.bootstrap?.event.title).toBe("Courtyard Social");
  });

  it.each([["a guest who isn't signed in", null], ["a signed-in guest", {uid: "guest-1"}]])(
    "says the page didn't load to %s, and opens it on the next try", async (_, user) => {
      runtime.user = user;
      getEventRuntimeBootstrap.mockRejectedValueOnce(new Error("offline"));
      const {result} = renderHook(
        () => useEventRuntimeController("runtime_123456789012345678901234"),
        {wrapper: wrapper()}
      );
      await waitFor(() => expect(result.current.stage).toBe("failed"));
      expect(result.current.status.message).toBe(eventRuntimeCopy.failedBody);

      getEventRuntimeBootstrap.mockRejectedValueOnce(new Error("offline"));
      await act(() => result.current.retryLoad());
      expect(result.current.stage).toBe("failed");
      expect(result.current.status.message).toBe(eventRuntimeCopy.failedBody);

      await act(() => result.current.retryLoad());
      expect(result.current.stage).toBe(user ? "profile" : "phone");
      expect(result.current.status.message).toBe("");
    });

  it("says the link doesn't work only when the server refused it", async () => {
    getEventRuntimeBootstrap.mockRejectedValue(Object.assign(new Error("not-found"), {code: "functions/not-found"}));
    const {result} = renderHook(
      () => useEventRuntimeController("runtime_123456789012345678901234"),
      {wrapper: wrapper()}
    );
    await waitFor(() => expect(result.current.stage).toBe("unavailable"));
    expect(result.current.status.message).toBe(eventRuntimeCopy.eventUnavailable);
  });

  it("says the people to meet didn't load, and keeps them through a failed refresh", async () => {
    vi.useFakeTimers({shouldAdvanceTime: true});
    try {
      runtime.user = {uid: "guest-1"};
      const live = bootstrap({
        accessStatus: "ready",
        attendanceStatus: "checkedIn",
        eventId: "event-1",
        organizerId: "club-1",
        requiredFieldIds: ["displayName"],
        completedFieldIds: ["displayName"],
        runtimeProfile: null,
      });
      live.event.moduleIds = ["wingman_requests"] as never;
      getEventRuntimeBootstrap.mockImplementation(async () => ({...live}));
      const rhea = {uid: "guest-2", displayName: "Rhea"};
      fetchEventRuntimeWingmanCandidates
        .mockRejectedValueOnce(new Error("offline"))
        .mockResolvedValueOnce({candidates: [rhea]})
        .mockRejectedValueOnce(new Error("offline"));
      const {result} = renderHook(
        () => useEventRuntimeController("runtime_123456789012345678901234"),
        {wrapper: wrapper()}
      );
      await waitFor(() => expect(result.current.wingmanCandidatesFailed).toBe(true));
      await act(() => vi.advanceTimersByTimeAsync(15_000));
      expect(result.current.wingmanCandidates).toEqual([rhea]);
      expect(result.current.wingmanCandidatesFailed).toBe(false);
      await act(() => vi.advanceTimersByTimeAsync(15_000));
      expect(fetchEventRuntimeWingmanCandidates).toHaveBeenCalledTimes(3);
      expect(result.current.wingmanCandidates).toEqual([rhea]);
    } finally {
      vi.useRealTimers();
    }
  });

  it("keeps what the guest hasn't sent yet while the event moves on", async () => {
    runtime.user = {uid: "guest-1"};
    getEventRuntimeBootstrap.mockResolvedValue(bootstrap({
      accessStatus: "ready", attendanceStatus: "checkedIn", eventId: "event-1", organizerId: "club-1",
      requiredFieldIds: [], completedFieldIds: [], runtimeProfile: null,
    }));
    const {result} = renderHook(
      () => useEventRuntimeController("runtime_123456789012345678901234"),
      {wrapper: wrapper()}
    );
    await waitFor(() => expect(watchEventRuntimeLiveState).toHaveBeenCalled());
    const nothing = {
      assignments: [], compatibilityAnswerIds: [], feedback: null, lateArrival: null,
      mission: null, plan: null, standings: null, wingmanTargetUid: null,
    };
    const sent = {
      welcomeRating: 4, structureRating: 4, metNewPeopleCount: 2, safetyConcern: false,
      privateNote: "Good room",
    };
    const question = result.current.questionnaire.questions[0]!;
    const [first, second, third] = question.options.map((option) => option.id);
    act(() => runtime.says({...nothing, feedback: sent, compatibilityAnswerIds: [first]}));
    expect(result.current.privateNote).toBe("Good room");
    expect(result.current.questionAnswers[question.id]).toBe(first);

    act(() => {
      result.current.setWingmanTargetUid("guest-2");
      result.current.setPrivateNote("Good room, but loud");
      result.current.selectQuestionAnswer(question.id, second!);
    });
    // The page listens again every 15 seconds: first it knows nothing, then the same as before.
    act(() => runtime.says(nothing));
    act(() => runtime.says({...nothing, feedback: {...sent}, compatibilityAnswerIds: [first]}));
    expect(result.current).toMatchObject({wingmanTargetUid: "guest-2", privateNote: "Good room, but loud"});
    expect(result.current.questionAnswers[question.id]).toBe(second);

    // What was sent from another phone since does show.
    act(() => runtime.says({
      ...nothing, wingmanTargetUid: "guest-3", compatibilityAnswerIds: [third],
      feedback: {...sent, privateNote: "See you next time"},
    }));
    expect(result.current).toMatchObject({wingmanTargetUid: "guest-3", privateNote: "See you next time"});
    expect(result.current.questionAnswers[question.id]).toBe(third);
  });

  it("opens live tools for a ready checked-in runtime identity", async () => {
    runtime.user = {uid: "guest-1"};
    getEventRuntimeBootstrap.mockResolvedValue(bootstrap({
      accessStatus: "ready",
      attendanceStatus: "checkedIn",
      eventId: "event-1",
      organizerId: "club-1",
      requiredFieldIds: ["displayName"],
      completedFieldIds: ["displayName"],
      runtimeProfile: {
        displayName: "Ari",
        gender: null,
        interestedInGenders: [],
        relationshipGoal: null,
        dateOfBirthMillis: null,
      },
    }));
    const {result} = renderHook(
      () => useEventRuntimeController("runtime_123456789012345678901234"),
      {wrapper: wrapper()}
    );
    await waitFor(() => expect(result.current.stage).toBe("runtime"));
    expect(checkInEventRuntime).not.toHaveBeenCalled();
    expect(watchEventRuntimeLiveState).toHaveBeenCalled();
    await waitFor(() => expect(heartbeatEventRuntimePresence)
      .toHaveBeenCalledWith("event-1"));
  });

  it("asks the host for help once per request, retrying with the same id", async () => {
    runtime.user = {uid: "guest-1"};
    getEventRuntimeBootstrap.mockResolvedValue(bootstrap({
      accessStatus: "ready",
      attendanceStatus: "checkedIn",
      eventId: "event-1",
      organizerId: "club-1",
      requiredFieldIds: ["displayName"],
      completedFieldIds: ["displayName"],
      runtimeProfile: {
        displayName: "Ari",
        gender: null,
        interestedInGenders: [],
        relationshipGoal: null,
        dateOfBirthMillis: null,
      },
    }));
    requestEventRuntimeHostHelp
      .mockRejectedValueOnce(new Error("offline"))
      .mockResolvedValue({caseId: "case:abc", status: "open", replayed: false});
    const {result} = renderHook(
      () => useEventRuntimeController("runtime_123456789012345678901234"),
      {wrapper: wrapper()}
    );
    await waitFor(() => expect(result.current.stage).toBe("runtime"));

    await act(() => result.current.requestHostHelp());
    await act(() => result.current.requestHostHelp());
    await act(() => result.current.requestHostHelp());

    const ids = requestEventRuntimeHostHelp.mock.calls.map(([payload]) => payload.requestId);
    expect(ids[0]).toBe(ids[1]);
    expect(ids[2]).not.toBe(ids[1]);
    expect(requestEventRuntimeHostHelp.mock.calls[0][0]).toEqual({
      publicRuntimeId: "runtime_123456789012345678901234",
      requestId: ids[0],
      category: "other",
    });
    expect(result.current.status).toEqual({
      message: "The host knows you need a hand. Someone will find you.",
      tone: "is-success",
    });
  });

  it("does not grant attendance from a static runtime link", async () => {
    runtime.user = {uid: "guest-1"};
    getEventRuntimeBootstrap.mockResolvedValue(bootstrap({
      accessStatus: "ready",
      attendanceStatus: "registered",
      eventId: "event-1",
      organizerId: "club-1",
      requiredFieldIds: ["displayName"],
      completedFieldIds: ["displayName"],
      runtimeProfile: {
        displayName: "Ari",
        gender: null,
        interestedInGenders: [],
        relationshipGoal: null,
        dateOfBirthMillis: null,
      },
    }));

    const {result} = renderHook(
      () => useEventRuntimeController("runtime_123456789012345678901234"),
      {wrapper: wrapper()}
    );

    await waitFor(() => expect(result.current.stage).toBe("venue"));
    expect(checkInEventRuntime).not.toHaveBeenCalled();
    expect(watchEventRuntimeLiveState).not.toHaveBeenCalled();
  });

  it("redeems a live venue session before opening runtime tools", async () => {
    runtime.user = {uid: "guest-1"};
    let checkedIn = false;
    getEventRuntimeBootstrap.mockImplementation(async () => bootstrap({
      accessStatus: "ready",
      attendanceStatus: checkedIn ? "checkedIn" : "registered",
      eventId: "event-1",
      organizerId: "club-1",
      requiredFieldIds: ["displayName"],
      completedFieldIds: ["displayName"],
      runtimeProfile: {
        displayName: "Ari",
        gender: null,
        interestedInGenders: [],
        relationshipGoal: null,
        dateOfBirthMillis: null,
      },
    }));
    checkInEventRuntime.mockImplementation(async () => {
      checkedIn = true;
      return {status: "checkedIn", alreadyCheckedIn: false};
    });

    const {result} = renderHook(
      () => useEventRuntimeController(
        "runtime_123456789012345678901234",
        "signed-live-session"
      ),
      {wrapper: wrapper()}
    );

    await waitFor(() => expect(result.current.stage).toBe("runtime"));
    expect(checkInEventRuntime).toHaveBeenCalledWith({
      publicRuntimeId: "runtime_123456789012345678901234",
      venueSessionToken: "signed-live-session",
    });
  });

  it("shares a stable attendee link and records only the Catch share action", async () => {
    runtime.user = {uid: "guest-1"};
    getEventRuntimeBootstrap.mockResolvedValue(bootstrap({
      accessStatus: "ready",
      attendanceStatus: "checkedIn",
      eventId: "event-1",
      organizerId: "club-1",
      requiredFieldIds: ["displayName"],
      completedFieldIds: ["displayName"],
      runtimeProfile: {
        displayName: "Ari",
        gender: null,
        interestedInGenders: [],
        relationshipGoal: null,
        dateOfBirthMillis: null,
      },
    }));
    const share = vi.fn().mockResolvedValue(undefined);
    Object.defineProperty(navigator, "share", {
      configurable: true,
      value: share,
    });
    const {result} = renderHook(
      () => useEventRuntimeController("runtime_123456789012345678901234"),
      {wrapper: wrapper()}
    );
    await waitFor(() => expect(result.current.stage).toBe("runtime"));
    await waitFor(() => expect(result.current.attendeeInviteLink).not.toBeNull());

    await act(async () => result.current.shareEvent());

    expect(createEventRuntimeAttendeeInviteLink).toHaveBeenCalledWith(
      "event-1",
      "Shared by a guest"
    );
    expect(share).toHaveBeenCalledWith(expect.objectContaining({
      title: "Courtyard Social",
      url: expect.stringMatching(/\/invite\/v2_invite-1_secret$/u),
    }));
    expect(recordEventRuntimeShareIntent).toHaveBeenCalledWith({
      eventId: "event-1",
      inviteLinkId: "invite-1",
      channelHint: "systemShare",
    });
  });

  it("keeps assigned suggestions unselected in the default opt-in mode", async () => {
    runtime.user = {uid: "guest-1"};
    const ended = bootstrap({
      accessStatus: "ready",
      attendanceStatus: "checkedIn",
      eventId: "event-1",
      organizerId: "club-1",
      requiredFieldIds: ["displayName"],
      completedFieldIds: ["displayName"],
      runtimeProfile: {
        displayName: "Ari",
        gender: null,
        interestedInGenders: [],
        relationshipGoal: null,
        dateOfBirthMillis: null,
      },
    });
    ended.event.endTimeMillis = Date.now() - 1_000;
    getEventRuntimeBootstrap.mockResolvedValue(ended);

    const {result} = renderHook(
      () => useEventRuntimeController("runtime_123456789012345678901234"),
      {wrapper: wrapper()}
    );

    await waitFor(() => expect(result.current.conversationGraph).not.toBeNull());
    expect(result.current.selectedConversationUids).toEqual([]);
    expect(result.current.conversationGraph?.candidates[0]).toEqual({
      uid: "guest-2",
      displayName: "Rhea",
      assigned: true,
    });

    act(() => result.current.toggleConversationUid("guest-2"));
    await act(async () => result.current.submitConversationGraph());

    expect(submitEventSuccessConversationGraph).toHaveBeenCalledWith({
      eventId: "event-1",
      selectedUids: ["guest-2"],
      skipped: false,
    });
  });

  it("honors configured opt-out preselection returned by the server", async () => {
    runtime.user = {uid: "guest-1"};
    const ended = bootstrap({
      accessStatus: "ready",
      attendanceStatus: "checkedIn",
      eventId: "event-1",
      organizerId: "club-1",
      requiredFieldIds: ["displayName"],
      completedFieldIds: ["displayName"],
      runtimeProfile: {
        displayName: "Ari",
        gender: null,
        interestedInGenders: [],
        relationshipGoal: null,
        dateOfBirthMillis: null,
      },
    });
    ended.event.endTimeMillis = Date.now() - 1_000;
    getEventRuntimeBootstrap.mockResolvedValue(ended);
    getEventSuccessConversationGraph.mockResolvedValue({
      eventId: "event-1",
      consentMode: "optOut",
      prompt: "Who were your teammates?",
      candidates: [
        {uid: "guest-2", displayName: "Rhea", assigned: true},
      ],
      selectedUids: ["guest-2"],
      submissionStatus: "unsubmitted",
    });

    const {result} = renderHook(
      () => useEventRuntimeController("runtime_123456789012345678901234"),
      {wrapper: wrapper()}
    );

    await waitFor(() => expect(result.current.conversationGraph).not.toBeNull());
    expect(result.current.selectedConversationUids).toEqual(["guest-2"]);
  });

  it("starts a first hello without a QR, and sends a rating only once both are picked", async () => {
    runtime.user = {uid: "guest-1"};
    getEventRuntimeBootstrap.mockResolvedValue(bootstrap({
      accessStatus: "ready", attendanceStatus: "checkedIn", eventId: "event-1", organizerId: "club-1",
      requiredFieldIds: [], completedFieldIds: [], runtimeProfile: null,
    }));
    const {result} = renderHook(
      () => useEventRuntimeController("runtime_123456789012345678901234"),
      {wrapper: wrapper()}
    );
    await waitFor(() => expect(result.current.stage).toBe("runtime"));

    await act(() => result.current.startFirstHello());
    expect(startEventRuntimeFirstHello).toHaveBeenCalledExactlyOnceWith({eventId: "event-1"});
    expect(result.current.status.message).toBe("");
    act(() => result.current.skipFirstHello());
    expect(result.current.firstHelloSkipped).toBe(true);

    expect(result.current.welcomeRating).toBeNull();
    act(() => result.current.setWelcomeRating(5));
    await act(() => result.current.submitFeedback());
    expect(saveEventRuntimeFeedback).not.toHaveBeenCalled();
    expect(result.current.status.message).toBe(eventRuntimeCopy.feedbackMissing);
    act(() => result.current.setStructureRating(3));
    await act(() => result.current.submitFeedback());
    expect(saveEventRuntimeFeedback.mock.calls[0]![1]).toMatchObject({welcomeRating: 5, structureRating: 3});
  });
});

it("discards private runtime bootstrap that completes after sign-out", async () => {
  getEventRuntimeBootstrap.mockReset().mockResolvedValue(bootstrap());
  let auth!: (user: typeof runtime.user) => void;
  let resolve!: (value: unknown) => void;
  runtime.user = {uid: "first"};
  watchEventRuntimeAuthState.mockImplementationOnce((callback) => {
    auth = callback; callback(runtime.user); return vi.fn();
  });
  getEventRuntimeBootstrap.mockImplementationOnce(() => new Promise((done) => {resolve = done;}));
  const {result} = renderHook(() => useEventRuntimeController("runtime-one"), {wrapper: wrapper()});
  act(() => auth(null));
  await waitFor(() => expect(result.current.stage).toBe("phone"));
  await act(async () => resolve(bootstrap({eventId: "event-1", runtimeProfile: {
    displayName: "Private guest", gender: "woman", interestedInGenders: [],
  }})));
  expect(result.current.bootstrap?.participant).toBeNull();
  expect(result.current.displayName).toBe("");
  expect(result.current.liveState.assignments).toEqual([]);
  expect(result.current.stage).toBe("phone");
});

it("sends another code, says why one failed, and goes back to change the number", async () => {
  runtime.user = null;
  getEventRuntimeBootstrap.mockResolvedValue(bootstrap());
  const clear = vi.fn();
  beginPhone.mockResolvedValue({clear, confirm: vi.fn().mockRejectedValue(Object.assign(new Error("x"), {code: "auth/code-expired"}))});
  const {result} = renderHook(() => useEventRuntimeController("runtime_123456789012345678901234"), {wrapper: wrapper()});
  await waitFor(() => expect(result.current.stage).toBe("phone"));
  const event = {preventDefault: vi.fn()} as never;
  act(() => result.current.setPhoneNumber("+919000000001"));
  await act(async () => {await result.current.handlePhoneSubmit(event);});
  expect(result.current).toMatchObject({stage: "otp", resendIn: 60});
  act(() => result.current.setCode("123456"));
  await act(async () => {await result.current.handleCodeSubmit(event);});
  expect(result.current).toMatchObject({stage: "otp", code: "", resendIn: 0, status: {message: "That code has expired. Ask for a new one.", tone: "is-error"}});
  await act(async () => {await result.current.resendCode();});
  expect(beginPhone).toHaveBeenCalledTimes(2);
  act(() => result.current.changePhone());
  expect(result.current).toMatchObject({stage: "phone", phoneNumber: "+919000000001", resendIn: 0, status: {message: ""}});
  expect(clear).toHaveBeenCalled();
});
