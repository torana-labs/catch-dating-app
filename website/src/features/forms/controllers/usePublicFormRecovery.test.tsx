import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import type {PropsWithChildren} from "react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";

const api = vi.hoisted(() => ({
  beginOrganizerFormResponse: vi.fn(),
  beginPublicEventPhoneVerification: vi.fn(),
  completePublicFormEmailSignIn: vi.fn(),
  createOrganizerFormAssetIntent: vi.fn(),
  finalizeOrganizerFormAsset: vi.fn(),
  findOrganizerFormPayment: vi.fn(),
  getOrganizerFormPayment: vi.fn(),
  getPublicOrganizerForm: vi.fn(),
  listParticipantFormActivity: vi.fn(),
  prepareOrganizerFormPayment: vi.fn(),
  promoteFormCommunicationIntent: vi.fn(),
  saveOrganizerFormResponseDraft: vi.fn(),
  sendPublicFormEmailSignInLink: vi.fn(),
  submitOrganizerFormResponse: vi.fn(),
  uploadOrganizerFormAsset: vi.fn(),
  watchPublicFormAuthState: vi.fn(),
  withdrawOrganizerFormResponse: vi.fn(),
}));
vi.mock("../../../shared/firebase/firebase", () => api);

import {publicFormsCopy} from "@content/forms";
import {usePublicFormController} from "./usePublicFormController";

const validation = {minLength: null, maxLength: null, patternPreset: null, customError: null,
  maxFileCount: null, allowedMimeTypes: [], maxFileSizeBytes: null};
const question = (questionId: string, kind = "shortText") => ({questionId, label: questionId, kind,
  required: false, options: [{optionId: "yes", value: "yes", label: "Yes"}, {optionId: "no", value: "no", label: "No"}],
  canonicalFieldId: null, privacyClass: "organizerCustom", validation});
const whatsapp = {termsVersion: "form-whatsapp-v1", organizerWhatsapp: "Organizer WhatsApp", catchWhatsapp: null};
const form = {publicFormId: "form", formId: "form-1", versionId: "version-1", availabilityStatus: "active",
  availabilityMessage: "Open", organizer: {name: "Demo organizer"}, messagingOffer: whatsapp,
  definition: {identityPolicy: "phoneVerified", payment: null as unknown, logicRules: [] as unknown[],
    consent: {consentCopy: "Share my answers"},
    sections: [{sectionId: "details", title: "Details", questions: [question("name"), question("photo", "file")]}]}};
type Form = typeof form;
const second: Form = {...form, versionId: "version-2"};
const full: Form = {...form, availabilityStatus: "full", availabilityMessage: "We're full"};
const paid: Form = {...form, definition: {...form.definition, payment: {amountPaise: 10000, currency: "INR"}}};
const draft = (of: Form = form, draftId = "draft-1") => ({draftId, draftToken: null, revision: 1, form: of,
  identityKind: "phoneVerified", answers: {}, consentAccepted: false, expiresAtMillis: 100000});
const receipt = {responseId: "response-1", formId: "form-1", versionId: "version-1", status: "submitted",
  withdrawalToken: null, submittedAtMillis: 1, completion: {title: "Received"}};
const refusal = (code: string, message = code) => Object.assign(new Error(message), {code: `functions/${code}`});
const lost = () => refusal("internal");
const locked = () => refusal("failed-precondition", "This response draft is no longer editable.");
const anotherTab = () => refusal("aborted", "This response changed on another tab. Reload and try again.");

function wrapper({children}: PropsWithChildren) {
  const client = new QueryClient({defaultOptions: {mutations: {retry: false}, queries: {retry: false}}});
  return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
}

let signIn: (user: {uid: string; phoneNumber: string} | null) => void;
const person = {uid: "person-1", phoneNumber: "+919876543210"};

beforeEach(() => {
  vi.resetAllMocks();
  window.localStorage.clear();
  window.sessionStorage.clear();
  signedIn(person);
  api.getPublicOrganizerForm.mockResolvedValue(form);
  api.beginOrganizerFormResponse.mockResolvedValue(draft());
  api.findOrganizerFormPayment.mockResolvedValue({payment: null});
  let revision = 1;
  api.saveOrganizerFormResponseDraft.mockImplementation(async () => ({revision: ++revision, expiresAtMillis: 200000}));
  api.submitOrganizerFormResponse.mockResolvedValue(receipt);
});
afterEach(() => {cleanup(); vi.useRealTimers();});

function signedIn(user: typeof person | null) {
  api.watchPublicFormAuthState.mockImplementation((listener) => {signIn = listener; listener(user); return vi.fn();});
}

const opened = () => renderHook(() => usePublicFormController("form"), {wrapper}).result;
type Page = ReturnType<typeof opened>;

/** The form with a name and a yes to its terms, on the review page. */
async function ready(change?: (page: Page) => void) {
  const page = opened();
  await waitFor(() => expect(page.current.hasDraft).toBe(true));
  act(() => {
    page.current.updateAnswer("name", "Tara");
    page.current.updateConsent(true);
    change?.(page);
  });
  await act(async () => {await page.current.nextSection();});
  expect(page.current.stage).toBe("review");
  return page;
}
const send = (page: Page) => act(async () => {await page.current.submit();});

describe("a guest's form always has a way on", () => {
  it("keeps the answers and offers another try when a verified guest's draft gets no reply", async () => {
    signedIn(null);
    const page = opened();
    await waitFor(() => expect(page.current.stage).toBe("form"));
    act(() => page.current.updateAnswer("name", "Tara"));
    api.beginOrganizerFormResponse.mockRejectedValueOnce(lost());
    act(() => signIn(person));
    await waitFor(() => expect(page.current).toMatchObject({stage: "unavailable", blocked: "load"}));
    act(() => page.current.retryLoading());
    await waitFor(() => expect(page.current).toMatchObject({stage: "form", hasDraft: true, answers: {name: "Tara"}}));
  });

  it("says nothing of saving while there is no draft to save to", async () => {
    signedIn(null);
    const page = opened();
    await waitFor(() => expect(page.current.stage).toBe("form"));
    act(() => page.current.updateAnswer("name", "Tara"));
    expect(page.current.saveState).toBe("idle");
    await act(async () => {await page.current.nextSection();});
    expect(page.current.saveState).toBe("idle");
  });

  it("goes on from any save whose reply was lost, not only the last", async () => {
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(lost()).mockRejectedValueOnce(lost());
    const page = await ready();
    act(() => page.current.setStage("form"));
    act(() => page.current.updateAnswer("name", "Tara R"));
    await act(async () => {await page.current.nextSection();});
    act(() => page.current.updateAnswer("name", "Tara Rao"));
    // The first arrived, the second never left the phone.
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(anotherTab());
    api.beginOrganizerFormResponse.mockResolvedValue({...draft(), revision: 2, answers: {name: "Tara"}, consentAccepted: true});
    await send(page);
    expect(api.saveOrganizerFormResponseDraft).toHaveBeenLastCalledWith(
      expect.objectContaining({expectedRevision: 2, answers: {name: "Tara Rao"}}));
    expect(page.current.stage).toBe("complete");
  });

  it("leaves out a hidden question's half-typed answer, and keeps a valid one", async () => {
    const choosing: Form = {...form, definition: {...form.definition,
      sections: [{...form.definition.sections[0], questions: [question("name"), question("byEmail", "singleChoice"),
        question("email", "email"), question("note")]}],
      logicRules: ["email", "note"].map((id) => ({action: "showQuestion", targetQuestionId: id, conditionMode: "all",
        conditions: [{questionId: "byEmail", operator: "equals", expectedValues: ["yes"]}]}))}};
    api.getPublicOrganizerForm.mockResolvedValue(choosing);
    api.beginOrganizerFormResponse.mockResolvedValue(draft(choosing));
    const page = await ready(({current}) => {
      current.updateAnswer("byEmail", "yes");
      current.updateAnswer("email", "tara@");
      current.updateAnswer("note", "Later");
      current.updateAnswer("byEmail", "no");
    });
    await send(page);
    expect(page.current.stage).toBe("complete");
    expect(api.saveOrganizerFormResponseDraft).toHaveBeenLastCalledWith(
      expect.objectContaining({answers: {name: "Tara", byEmail: "no", note: "Later"}}));
  });

  it("shows the version the draft belongs to when it was published before the guest verified", async () => {
    signedIn(null);
    const page = opened();
    await waitFor(() => expect(page.current.stage).toBe("form"));
    act(() => {
      page.current.updateAnswer("name", "Tara");
      page.current.updateConsent(true);
    });
    api.beginOrganizerFormResponse.mockResolvedValue(draft(second));
    act(() => signIn(person));
    await waitFor(() => expect(page.current.hasDraft).toBe(true));
    expect(page.current).toMatchObject({form: {versionId: "version-2"}, answers: {name: "Tara"},
      consentAccepted: false, status: {message: publicFormsCopy.formChanged}});
    act(() => page.current.updateConsent(true));
    await send(page);
    expect(page.current.stage).toBe("complete");
    expect(api.saveOrganizerFormResponseDraft).toHaveBeenCalled();
  });

  it("says that files have to be added again when the form changed", async () => {
    const page = await ready(({current}) => current.updateAnswer("photo", ["photo-1"]));
    api.submitOrganizerFormResponse.mockRejectedValueOnce(refusal("failed-precondition"));
    api.getPublicOrganizerForm.mockResolvedValue(second);
    api.beginOrganizerFormResponse.mockResolvedValue(draft(second, "draft-2"));
    await send(page);
    expect(page.current).toMatchObject({stage: "form", answers: {name: "Tara"},
      status: {message: publicFormsCopy.formChangedFiles}});
    expect(page.current.answers).not.toHaveProperty("photo");
  });
});

describe("a draft that can't go on", () => {
  it("starts again with the same answers when it ran out", async () => {
    const page = await ready();
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(
      refusal("deadline-exceeded", "This response draft expired."));
    api.beginOrganizerFormResponse.mockResolvedValue(draft(form, "draft-2"));
    await send(page);
    expect(page.current).toMatchObject({stage: "form", answers: {name: "Tara"}, consentAccepted: true,
      status: {message: publicFormsCopy.draftExpired}});
    await send(page);
    expect(page.current.stage).toBe("complete");
    expect(api.submitOrganizerFormResponse).toHaveBeenCalledExactlyOnceWith(expect.objectContaining({draftId: "draft-2"}));
  });

  it("sends this page's answers over another tab's only on a second Send", async () => {
    const page = await ready();
    act(() => page.current.setStage("form"));
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(anotherTab()).mockRejectedValueOnce(anotherTab());
    api.beginOrganizerFormResponse.mockResolvedValue({...draft(), revision: 7, answers: {name: "Meera"}});
    // Going on finds it out first, but the review page doesn't say so.
    await act(async () => {await page.current.nextSection();});
    expect(page.current).toMatchObject({stage: "review", saveError: publicFormsCopy.otherTabSave});
    expect(api.beginOrganizerFormResponse).toHaveBeenCalledOnce();
    await send(page);
    expect(page.current).toMatchObject({stage: "review", status: {message: publicFormsCopy.otherTabSend}});
    expect(api.submitOrganizerFormResponse).not.toHaveBeenCalled();
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(anotherTab());
    await send(page);
    expect(api.saveOrganizerFormResponseDraft).toHaveBeenLastCalledWith(
      expect.objectContaining({expectedRevision: 7, answers: {name: "Tara"}}));
    expect(page.current.stage).toBe("complete");
  });

  it("finds that the other tab sent it before the form that is full by now", async () => {
    const page = await ready();
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(anotherTab()).mockRejectedValueOnce(locked());
    await send(page);
    api.beginOrganizerFormResponse.mockRejectedValue(refusal("failed-precondition", "We're full"));
    api.getPublicOrganizerForm.mockResolvedValue(full);
    await send(page);
    expect(page.current).toMatchObject({stage: "unavailable", blocked: "used"});
  });

  it("sends nothing from a draft of its own once another tab sent the form", async () => {
    const page = await ready();
    window.localStorage.setItem("catch:form:form:receipt", JSON.stringify({...receipt, cacheOwnerUid: "person-1"}));
    await send(page);
    expect(page.current).toMatchObject({stage: "complete", status: {message: publicFormsCopy.sentFromOtherTab}});
    expect(api.submitOrganizerFormResponse).not.toHaveBeenCalled();
  });

  it.each([["a form", "person-1"], ["a form without sign-in", null]])(
    "makes one response when two tabs send %s at once", async (_what, uid) => {
      if (!uid) {
        signedIn(null);
        const open = {...form, definition: {...form.definition, identityPolicy: "anonymous"}};
        api.getPublicOrganizerForm.mockResolvedValue(open);
        api.beginOrganizerFormResponse.mockResolvedValue({...draft(open), identityKind: "anonymous", draftToken: "token"});
        api.submitOrganizerFormResponse.mockResolvedValue({...receipt, withdrawalToken: "take-back"});
      }
      let last: Promise<unknown> = Promise.resolve();
      vi.stubGlobal("navigator", Object.assign(Object.create(navigator), {locks: {
        request: (_name: string, _wait: unknown, run: () => Promise<unknown>) => (last = last.then(run, run)),
      }}));
      try {
        const [one, two] = [await ready(), await ready()];
        await act(async () => {await Promise.all([one.current.submit(), two.current.submit()]);});
        expect(api.submitOrganizerFormResponse).toHaveBeenCalledOnce();
        expect(one.current.stage).toBe("complete");
        expect(two.current).toMatchObject({stage: "complete", status: {message: publicFormsCopy.sentFromOtherTab}});
      } finally {vi.unstubAllGlobals();}
    });

  it.each([["the browser refuses a turn", false], ["its turn came and the send was lost", true]])(
    "sends once when %s", async (_what, turn) => {
      const request = vi.fn(async (_name: string, _wait: unknown, run: () => Promise<unknown>) => {
        if (!turn) throw new DOMException("No storage", "SecurityError");
        return run();
      });
      vi.stubGlobal("navigator", Object.assign(Object.create(navigator), {locks: {request}}));
      try {
        const page = await ready();
        if (turn) api.submitOrganizerFormResponse.mockRejectedValueOnce(lost());
        await send(page);
        expect(request).toHaveBeenCalledOnce();
        expect(api.submitOrganizerFormResponse).toHaveBeenCalledOnce();
        expect(page.current.stage).toBe(turn ? "review" : "complete");
      } finally {vi.unstubAllGlobals();}
    });

  it("stops waiting for a tab that keeps its turn", async () => {
    vi.stubGlobal("navigator", Object.assign(Object.create(navigator), {locks: {
      request: (_name: string, {signal}: {signal: AbortSignal}) => new Promise((_turn, refuse) => {
        signal.addEventListener("abort", () => refuse(signal.reason));
      }),
    }}));
    try {
      const page = await ready();
      vi.useFakeTimers();
      let sent: Promise<unknown> = Promise.resolve();
      act(() => {sent = page.current.submit();});
      await act(async () => {await vi.advanceTimersByTimeAsync(29_000);});
      expect(api.submitOrganizerFormResponse).not.toHaveBeenCalled();
      await act(async () => {await vi.advanceTimersByTimeAsync(2_000); await sent;});
      expect(api.submitOrganizerFormResponse).toHaveBeenCalledOnce();
      expect(page.current.stage).toBe("complete");
    } finally {vi.unstubAllGlobals();}
  });

  it("tells the other tab's choices from its own lost save", async () => {
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(lost()).mockRejectedValueOnce(anotherTab());
    const page = await ready();
    api.beginOrganizerFormResponse.mockResolvedValue({...draft(), revision: 2, answers: {name: "Tara"},
      consentAccepted: true, messagingChoices: {termsVersion: "form-whatsapp-v1", organizerWhatsapp: true, catchWhatsapp: false}});
    await send(page);
    expect(page.current.status.message).toBe(publicFormsCopy.otherTabSend);
  });

  it.each([["shows its receipt", true], ["offers a new response", false]])(
    "%s when another tab sent it", async (_what, known) => {
      const page = await ready();
      if (known) window.localStorage.setItem("catch:form:form:receipt", JSON.stringify({...receipt, cacheOwnerUid: "person-1"}));
      api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(locked());
      await send(page);
      expect(page.current).toMatchObject(known ? {stage: "complete", receipt: {responseId: "response-1"},
        status: {message: publicFormsCopy.sentFromOtherTab}} :
        {stage: "unavailable", blocked: "used"});
    });

  it("says so when a new version drops what the guest typed", async () => {
    const page = await ready();
    const other: Form = {...second, definition: {...form.definition,
      sections: [{...form.definition.sections[0], questions: [question("city")]}]}};
    api.submitOrganizerFormResponse.mockRejectedValueOnce(refusal("failed-precondition"));
    api.getPublicOrganizerForm.mockResolvedValue(other);
    api.beginOrganizerFormResponse.mockResolvedValue(draft(other, "draft-2"));
    await send(page);
    expect(page.current).toMatchObject({stage: "form", answers: {}, status: {message: publicFormsCopy.formChangedLost},
      unplacedAnswers: [{label: "name", value: "Tara"}]});
  });

  it("leaves an answer cleared that the guest cleared", async () => {
    const page = await ready(({current}) => current.updateAnswer("name", ""));
    api.submitOrganizerFormResponse.mockRejectedValueOnce(refusal("failed-precondition"));
    api.getPublicOrganizerForm.mockResolvedValue(second);
    api.beginOrganizerFormResponse.mockResolvedValue({...draft(second, "draft-2"), prefillSuggestions: {name: "Tara"}});
    await send(page);
    expect(page.current).toMatchObject({stage: "form", answers: {name: ""}});
  });

  it("forgets the answers it kept once their guest signs out", async () => {
    await ready();
    expect(window.sessionStorage.getItem("catch:form:form:answers")).toContain("Tara");
    act(() => signIn(null));
    expect(window.sessionStorage.getItem("catch:form:form:answers")).toBeNull();
  });

  it("keeps what was saved with an earlier version readable after a reload", async () => {
    await ready(({current}) => current.updateAnswer("photo", ["photo-1"]));
    cleanup();
    const other: Form = {...second, definition: {...form.definition,
      sections: [{...form.definition.sections[0], questions: [question("city")]}]}};
    api.getPublicOrganizerForm.mockResolvedValue(other);
    api.beginOrganizerFormResponse.mockRejectedValueOnce(refusal("already-exists")).mockResolvedValue(draft(other, "draft-2"));
    const page = opened();
    await waitFor(() => expect(page.current.hasDraft).toBe(true));
    expect(page.current).toMatchObject({answers: {}, consentAccepted: false,
      unplacedAnswers: [{label: "name", value: "Tara"}], status: {message: publicFormsCopy.formChangedLost}});
    // Still there after the next save and another reload.
    act(() => page.current.updateAnswer("city", "Pune"));
    await act(async () => {await page.current.nextSection();});
    cleanup();
    const again = opened();
    await waitFor(() => expect(again.current.hasDraft).toBe(true));
    expect(again.current.unplacedAnswers).toEqual([{label: "name", value: "Tara"}]);
  });

  it("brings saved answers back after a reload when their draft ran out, but never to another account", async () => {
    for (const uid of ["person-1", "person-2"]) {
      signedIn(person);
      api.beginOrganizerFormResponse.mockReset().mockResolvedValue(draft());
      await ready(({current}) => current.updateAnswer("photo", ["photo-1"]));
      cleanup();
      signedIn({...person, uid});
      // The new draft's reply is lost once too.
      api.beginOrganizerFormResponse.mockRejectedValueOnce(refusal("deadline-exceeded", "This response draft has expired."))
        .mockRejectedValueOnce(lost()).mockResolvedValue(draft(form, "draft-2"));
      const page = opened();
      await waitFor(() => expect(page.current.blocked).toBe("load"));
      act(() => page.current.retryLoading());
      await waitFor(() => expect(page.current.hasDraft).toBe(true));
      const same = uid === "person-1";
      expect(page.current).toMatchObject({status: {message: same ? publicFormsCopy.filesDropped : ""}});
      expect(page.current.answers).toEqual(same ? {name: "Tara"} : {});
      cleanup();
    }
  });

  it("never tells the next account about the last one's files", async () => {
    const page = await ready(({current}) => current.updateAnswer("photo", ["photo-1"]));
    await send(page);
    await act(async () => {await page.current.withdraw();});
    act(() => signIn({uid: "person-2", phoneNumber: "+919876543211"}));
    await waitFor(() => expect(page.current).toMatchObject({stage: "form", hasDraft: true}));
    expect(page.current).toMatchObject({answers: {}, status: {message: ""}});
  });

  it("moves on once for a double press, and never for an account that left", async () => {
    const page = opened();
    await waitFor(() => expect(page.current.hasDraft).toBe(true));
    let saved!: (value: unknown) => void;
    api.saveOrganizerFormResponseDraft.mockImplementationOnce(() => new Promise((resolve) => {saved = resolve;}));
    let first!: Promise<void>;
    act(() => {first = page.current.nextSection(); void page.current.nextSection();});
    await waitFor(() => expect(saved).toBeTypeOf("function"));
    expect(api.saveOrganizerFormResponseDraft).toHaveBeenCalledOnce();
    act(() => signIn({uid: "person-2", phoneNumber: "+919876543211"}));
    await act(async () => {saved({revision: 2, expiresAtMillis: 1}); await first;});
    expect(page.current).toMatchObject({stage: "form", saveState: "idle"});
  });
});

describe("a Send that got no answer", () => {
  async function unanswered(change?: (page: Page) => void) {
    const page = await ready(change);
    api.submitOrganizerFormResponse.mockRejectedValueOnce(lost());
    await send(page);
    expect(page.current.status.message).toBe(publicFormsCopy.sendUnconfirmed);
    return page;
  }

  it("is never called unsent while the phone is offline", async () => {
    const page = await unanswered();
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(lost());
    await send(page);
    expect(page.current.status.message).toBe(publicFormsCopy.sendUnconfirmed);
  });

  it("is called unsent once a save shows that it never arrived", async () => {
    const page = await unanswered();
    api.submitOrganizerFormResponse.mockRejectedValueOnce(refusal("invalid-argument", "Name is required."));
    await send(page);
    expect(page.current.status.message).toBe("Name is required.");
  });

  it("says that later changes weren't sent when it had arrived", async () => {
    const page = await unanswered();
    act(() => page.current.updateAnswer("name", "Tara Rao"));
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(locked());
    await send(page);
    expect(page.current).toMatchObject({stage: "complete", status: {message: publicFormsCopy.earlierSent}});
    expect(api.submitOrganizerFormResponse.mock.calls[1]).toEqual(api.submitOrganizerFormResponse.mock.calls[0]);
  });

  it("says where to stop WhatsApp messages when that yes was taken back too late", async () => {
    const page = await unanswered(({current}) => current.updateMessagingChoice("organizerWhatsapp", true));
    act(() => page.current.updateMessagingChoice("organizerWhatsapp", false));
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(locked());
    await send(page);
    expect(page.current.status.message).toBe(`${publicFormsCopy.earlierSent} ${publicFormsCopy.earlierWhatsappOn}`);
  });

  it("never offers to turn on a WhatsApp yes that was taken back", async () => {
    const offering = {...form, messagingOffer: {...whatsapp, termsVersion: "form-whatsapp-v2",
      organizerWhatsapp: null, organizerMarketingWhatsapp: "Organizer news"}} as unknown as Form;
    api.getPublicOrganizerForm.mockResolvedValue(offering);
    api.beginOrganizerFormResponse.mockResolvedValue(draft(offering));
    const page = await unanswered(({current}) => current.updateMessagingChoice("organizerMarketingWhatsapp", true));
    act(() => page.current.updateMessagingChoice("organizerMarketingWhatsapp", false));
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(locked());
    await send(page);
    expect(page.current).toMatchObject({stage: "complete", pendingConsentResponseId: null,
      status: {message: `${publicFormsCopy.earlierSent} ${publicFormsCopy.earlierWhatsappOff}`}});
  });

  it("is found before the page says that a full form took nothing", async () => {
    const page = await unanswered();
    act(() => page.current.setStage("form"));
    api.getPublicOrganizerForm.mockResolvedValue(full);
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(locked());
    await act(async () => {await page.current.nextSection();});
    expect(page.current.stage).toBe("complete");
  });

  it("gives way to the news that another tab changed the answers since", async () => {
    const page = await unanswered();
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(anotherTab());
    await send(page);
    expect(page.current.status.message).toBe(publicFormsCopy.otherTabSend);
    expect(api.submitOrganizerFormResponse).toHaveBeenCalledOnce();
  });

  it("leads to the other tab's receipt when that is the one that arrived", async () => {
    const page = await unanswered();
    api.saveOrganizerFormResponseDraft.mockRejectedValue(locked());
    api.submitOrganizerFormResponse.mockRejectedValue(refusal("permission-denied", "Form response unavailable."));
    await send(page);
    expect(page.current).toMatchObject({stage: "unavailable", blocked: "used"});
  });

  it("is asked about once, however many saves find the draft locked", async () => {
    const page = await unanswered();
    act(() => page.current.setStage("form"));
    api.saveOrganizerFormResponseDraft.mockRejectedValue(locked());
    await act(async () => {await Promise.all([page.current.submit(), page.current.nextSection()]);});
    expect(api.submitOrganizerFormResponse).toHaveBeenCalledTimes(2);
    expect(page.current.stage).toBe("complete");
  });

  it("gives way to the closed form's page once the server knows nothing of it", async () => {
    const page = await unanswered();
    act(() => page.current.setStage("form"));
    api.getPublicOrganizerForm.mockResolvedValue(full);
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(refusal("failed-precondition", "The event is over."));
    api.submitOrganizerFormResponse.mockRejectedValueOnce(refusal("failed-precondition", "We're full"));
    await act(async () => {await page.current.nextSection();});
    expect(page.current.stage).toBe("notSent");
  });
});

describe("a crowded form", () => {
  it.each([["the form", api.getPublicOrganizerForm], ["a draft", api.beginOrganizerFormResponse]])(
    "opens by itself after %s was asked for too often", async (_what, call) => {
      vi.useFakeTimers({shouldAdvanceTime: true});
      const anonymous: Form = {...form, definition: {...form.definition, identityPolicy: "anonymous"}};
      signedIn(null);
      api.getPublicOrganizerForm.mockResolvedValue(anonymous);
      api.beginOrganizerFormResponse.mockResolvedValue(draft(anonymous));
      call.mockRejectedValueOnce(refusal("resource-exhausted")).mockRejectedValueOnce(refusal("resource-exhausted"));
      const page = opened();
      await waitFor(() => expect(page.current).toMatchObject({stage: "unavailable", blocked: "busy"}));
      await act(async () => {await vi.advanceTimersByTimeAsync(8000);});
      await waitFor(() => expect(call.mock.calls.length).toBeGreaterThanOrEqual(2));
      await act(async () => {await vi.advanceTimersByTimeAsync(8000);});
      await waitFor(() => expect(page.current).toMatchObject({stage: "form", blocked: null, hasDraft: true}));
    });
});

describe("a paid form", () => {
  beforeEach(() => {
    api.getPublicOrganizerForm.mockResolvedValue(paid);
    api.beginOrganizerFormResponse.mockResolvedValue(draft(paid));
  });

  it("goes back to the answers when a payment that was never made is refused", async () => {
    const page = await ready();
    api.prepareOrganizerFormPayment.mockRejectedValueOnce(lost());
    await send(page);
    expect(page.current.stage).toBe("payment");
    api.prepareOrganizerFormPayment.mockRejectedValueOnce(refusal("failed-precondition", "We're full"));
    api.getPublicOrganizerForm.mockResolvedValue({...paid, ...full, definition: paid.definition});
    await act(async () => {await page.current.payments.refresh();});
    expect(page.current).toMatchObject({stage: "notSent", answers: {name: "Tara"}});
    expect(window.localStorage.getItem("catch:form:form:payment")).toBeNull();
  });

  it("blames no other tab when the payment account changed", async () => {
    const page = await ready();
    api.prepareOrganizerFormPayment.mockRejectedValueOnce(refusal("aborted", "Payment account changed."));
    await send(page);
    expect(page.current.stage).toBe("review");
    expect(page.current.status.message).not.toBe(publicFormsCopy.otherTabSend);
    expect(page.current.status.message).not.toBe("");
  });

  it("stays with a payment that exists after all", async () => {
    const page = await ready();
    api.prepareOrganizerFormPayment.mockRejectedValueOnce(lost());
    await send(page);
    api.prepareOrganizerFormPayment.mockRejectedValueOnce(refusal("failed-precondition"));
    api.findOrganizerFormPayment.mockResolvedValue({payment: {paymentId: `fp_${"a".repeat(32)}`,
      status: "verifying", checkout: null, receipt: null}});
    await act(async () => {await page.current.payments.refresh();});
    expect(page.current.stage).toBe("payment");
    expect(page.current.payments.payment?.status).toBe("verifying");
  });

  it("says whose answers count when another tab went on to pay", async () => {
    const page = await ready();
    api.findOrganizerFormPayment.mockResolvedValue({payment: {paymentId: `fp_${"a".repeat(32)}`,
      status: "checkoutReady", checkout: null, receipt: null}});
    await send(page);
    expect(page.current).toMatchObject({stage: "payment", status: {message: publicFormsCopy.payingFromOtherTab}});
    expect(api.prepareOrganizerFormPayment).not.toHaveBeenCalled();
  });

  it("never leaves the answers for a payment another tab only asked for", async () => {
    const page = await ready();
    window.localStorage.setItem("catch:form:form:payment", JSON.stringify({uid: "person-1", paymentId: null,
      request: {draftId: "draft-1", draftToken: null, expectedRevision: 2, requestId: "request-of-another-tab"}}));
    api.prepareOrganizerFormPayment.mockRejectedValue(refusal("failed-precondition", "We're full"));
    api.saveOrganizerFormResponseDraft.mockRejectedValueOnce(anotherTab());
    await send(page);
    expect(page.current).toMatchObject({stage: "review", status: {message: publicFormsCopy.otherTabSend}});
    expect(api.prepareOrganizerFormPayment).not.toHaveBeenCalled();
  });

  it("asks for the files and the yes again after an expired payment", async () => {
    const page = await ready(({current}) => current.updateAnswer("photo", ["photo-1"]));
    const ended = {paymentId: `fp_${"a".repeat(32)}`, status: "expired", checkout: null, receipt: null};
    api.prepareOrganizerFormPayment.mockResolvedValueOnce(ended);
    await send(page);
    api.getOrganizerFormPayment.mockResolvedValue(ended);
    const changed: Form = {...paid, versionId: "version-2"};
    api.getPublicOrganizerForm.mockResolvedValue(changed);
    api.beginOrganizerFormResponse.mockResolvedValue(draft(changed, "draft-2"));
    await act(async () => {await page.current.restartAfterPayment();});
    expect(page.current).toMatchObject({stage: "form", answers: {name: "Tara"}, consentAccepted: false,
      status: {message: publicFormsCopy.formChangedFiles}});
    expect(page.current.answers).not.toHaveProperty("photo");
  });

  it("keeps the answers for when a form opens again after an expired payment", async () => {
    const page = await ready();
    const ended = {paymentId: `fp_${"a".repeat(32)}`, status: "expired", checkout: null, receipt: null};
    api.prepareOrganizerFormPayment.mockResolvedValueOnce(ended);
    await send(page);
    api.getOrganizerFormPayment.mockResolvedValue(ended);
    api.getPublicOrganizerForm.mockResolvedValue({...paid, ...full, definition: paid.definition});
    await act(async () => {await page.current.restartAfterPayment();});
    expect(page.current).toMatchObject({stage: "notSent", answers: {name: "Tara"}});
    api.getPublicOrganizerForm.mockResolvedValue(paid);
    await act(async () => {await page.current.retryClosed();});
    expect(page.current).toMatchObject({stage: "form", answers: {name: "Tara"}});
  });

  it("never calls a form crowded because an account's payments can't be listed", async () => {
    api.findOrganizerFormPayment.mockRejectedValue(refusal("resource-exhausted"));
    const page = opened();
    await waitFor(() => expect(page.current).toMatchObject({stage: "unavailable", blocked: "load"}));
  });

  it("says that no payment was found, and still opens the form on another try", async () => {
    api.findOrganizerFormPayment.mockRejectedValueOnce(lost());
    const page = opened();
    await waitFor(() => expect(page.current.blocked).toBe("load"));
    act(() => page.current.recoverPayment());
    await waitFor(() => expect(page.current).toMatchObject({stage: "unavailable", blocked: "load",
      status: {message: publicFormsCopy.paymentRecoveryEmpty, tone: ""}}));
    act(() => page.current.retryLoading());
    await waitFor(() => expect(page.current).toMatchObject({stage: "form", hasDraft: true}));
  });
});
