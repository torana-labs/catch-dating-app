import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {BrowserRouter, Route, Routes} from "react-router";
import {afterEach, describe, expect, it, vi} from "vitest";
import type {SalesDemoAuth} from "../model/salesDemoAuth";
import type {SalesDemoApi, SalesDemoPreview, SalesDemoSession, SalesDemoSetup} from
  "../model/salesDemoModel";
import {salesDemoFormEditorUrl} from "../model/salesDemoModel";
import {SalesDemoPage} from "./SalesDemoPage";
import {brand} from "@catch/brand";

const grant = "A".repeat(43);
const preview: SalesDemoPreview = {schemaVersion: 1, synthetic: true,
  invitationId: "invite-1", interactiveAvailable: true,
  expiresAt: "2099-01-01T00:00:00.000Z",
  notice: "Sample workflow only. No real messages, charges or admission.",
  preview: {brandName: "Sample Host", headline: "A private sample",
    scenario: "Try a synthetic application", steps: ["Review", "Reply", "Admit"],
    retainedTools: ["Current booking tool"], limitations: ["No real sends"],
    cta: "Try sample"}};
const completed: SalesDemoSession = {schemaVersion: 1, synthetic: true,
  sessionId: "session-1", invitationId: "invite-1", blueprintId: "blueprint-1",
  blueprintRevision: 1, createdAt: "2026-09-28T00:00:00Z",
  expiresAt: "2099-01-01T00:00:00Z", status: "completed",
  allowedActions: [], revision: 4, actionCount: 3, step: "complete",
  application: {applicantName: "Sample Applicant", request: "Sample request",
    review: "approved"}, reply: {status: "prepared", template: "welcome"},
  guest: {status: "admitted", displayName: "Sample Applicant"},
  assistanceRequested: false};
const manualSetup: SalesDemoSetup = {schemaVersion: 1,
  setupHash: "a".repeat(64), plan: {mode: "manual",
    requirements: ["Meet the Catch team"]}, organizerId: "organizer-1",
  formId: null, editorPath: null, publicationAuthority: false,
  status: "manual_setup"};
const templateSetup: SalesDemoSetup = {...manualSetup, status: "ready",
  plan: {mode: "template", templateId: "basic", templateVersion: 1,
    templateHash: "b".repeat(64), materializerVersion: 1,
    title: "Real host form", requirements: ["Review your form"]}};
function renderCompleted(setup: SalesDemoSetup) {
  window.history.replaceState(null, "", `/demo/invite-1#grant=${grant}`);
  const api: SalesDemoApi = {preview: vi.fn().mockResolvedValue(preview),
    start: vi.fn().mockResolvedValue(completed), getSession: vi.fn(),
    advance: vi.fn(), getSetup: vi.fn().mockResolvedValue(setup),
    preserve: vi.fn().mockResolvedValue({continuationId: "c".repeat(64),
      expiresAt: "2099-01-01T00:00:00Z", publicationAuthority: false}),
    prepareSetup: vi.fn().mockResolvedValue({...setup, status: "prepared",
      formId: "demo_123", editorPath: "/host/audience/forms/demo_123"})};
  const auth: SalesDemoAuth = {watch: (callback) => {
    callback({uid: "user-one", email: "host@example.test", emailVerified: true,
      phoneNumber: null}); return () => undefined;},
  signInGoogle: vi.fn(), beginPhone: vi.fn()};
  const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
  render(<QueryClientProvider client={client}><BrowserRouter><Routes>
    <Route path="/demo/:invitationId" element={<SalesDemoPage api={api} auth={auth} />} />
  </Routes></BrowserRouter></QueryClientProvider>);
  return api;
}

describe("private demo landing", () => {
  afterEach(() => {cleanup(); vi.unstubAllEnvs();
    window.history.replaceState(null, "", "/");});

  it("requests only the generic shell while signed out and never opens a session automatically", async () => {
    window.history.replaceState(null, "", `/demo/invite-1#grant=${grant}`);
    const generic: SalesDemoPreview = {...preview, interactiveAvailable: false, expiresAt: null,
      preview: {...preview.preview, brandName: "Catch", headline: "Private preview for you", scenario: "Verify the invited contact", steps: [], retainedTools: [], limitations: [], cta: "Verify contact"}};
    const api: SalesDemoApi = {preview: vi.fn().mockResolvedValue(generic), start: vi.fn(),
      getSession: vi.fn(), advance: vi.fn(), getSetup: vi.fn(), prepareSetup: vi.fn()};
    const auth: SalesDemoAuth = {watch: (callback) => {callback(null); return () => undefined;},
      signInGoogle: vi.fn(), beginPhone: vi.fn()};
    const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
    render(<QueryClientProvider client={client}><BrowserRouter><Routes>
      <Route path="/demo/:invitationId" element={<SalesDemoPage api={api} auth={auth} />} />
    </Routes></BrowserRouter></QueryClientProvider>);
    await screen.findByText("Verify the invited contact");
    expect(api.preview).toHaveBeenCalledExactlyOnceWith({invitationId: "invite-1"});
    expect(screen.queryByText("Sample Host")).toBeNull();
    expect(screen.queryByRole("button", {name: "Try a sample first"})).toBeNull();
    expect(api.start).not.toHaveBeenCalled(); expect(window.location.hash).toBe("");
  });

  it("removes the fragment and verifies the authenticated preview before explicit start", async () => {
    window.history.replaceState(null, "", `/demo/invite-1#grant=${grant}`);
    const api: SalesDemoApi = {preview: vi.fn().mockResolvedValue(preview),
      start: vi.fn().mockResolvedValue({} as SalesDemoSession),
      getSession: vi.fn(), advance: vi.fn(), getSetup: vi.fn(),
      prepareSetup: vi.fn()};
    const auth: SalesDemoAuth = {watch: (callback) => {
      callback({uid: "user-one", email: "host@example.test", emailVerified: true,
        phoneNumber: null}); return () => undefined;},
    signInGoogle: vi.fn(),
    beginPhone: vi.fn()};
    const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
    render(<QueryClientProvider client={client}><BrowserRouter><Routes>
      <Route path="/demo/:invitationId" element={<SalesDemoPage api={api} auth={auth} />} />
    </Routes></BrowserRouter></QueryClientProvider>);
    await waitFor(() => expect(screen.getByText("A private sample")).toBeTruthy());
    expect(window.location.hash).toBe("");
    expect(api.preview).toHaveBeenCalledWith({invitationId: "invite-1", grantToken: grant});
    expect(api.start).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", {name: "Try a sample first"}));
    await waitFor(() => expect(api.start).toHaveBeenCalledWith({
      invitationId: "invite-1", grantToken: grant, requestId: expect.any(String),
    }));
  });

  it("requires explicit sign-out before recovering another account without losing the grant", async () => {
    window.history.replaceState(null, "", `/demo/invite-1#grant=${grant}`);
    const api: SalesDemoApi = {preview: vi.fn().mockResolvedValue(preview),
      start: vi.fn().mockRejectedValue(new Error("permission-denied")),
      getSession: vi.fn(), advance: vi.fn(), getSetup: vi.fn(),
      prepareSetup: vi.fn()};
    let updateViewer: Parameters<SalesDemoAuth["watch"]>[0] = () => undefined;
    const auth: SalesDemoAuth = {watch: (callback) => {
      updateViewer = callback;
      callback({uid: "wrong-user", email: "wrong@example.test", emailVerified: true,
        phoneNumber: null}); return () => undefined;},
    signInGoogle: vi.fn(async () => updateViewer({uid: "invited-user",
      email: "invited@example.test", emailVerified: true, phoneNumber: null})),
    signOut: vi.fn(async () => updateViewer(null)),
    beginPhone: vi.fn()};
    const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
    render(<QueryClientProvider client={client}><BrowserRouter><Routes>
      <Route path="/demo/:invitationId" element={<SalesDemoPage api={api} auth={auth} />} />
    </Routes></BrowserRouter></QueryClientProvider>);
    fireEvent.click(await screen.findByRole("button", {name: "Try a sample first"}));
    await screen.findByText(/This account does not match/);
    expect(auth.signInGoogle).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", {name: "Sign out to recover a different account"}));
    await waitFor(() => expect(auth.signOut).toHaveBeenCalledOnce());
    fireEvent.click(await screen.findByRole("button", {name: "Continue with Google"}));
    await waitFor(() => expect(auth.signInGoogle).toHaveBeenCalledOnce());
    await screen.findByText(/invited@example.test/);
    fireEvent.click(screen.getByRole("button", {name: "Try a sample first"}));
    await waitFor(() => expect(api.start).toHaveBeenCalledTimes(2));
    const calls = vi.mocked(api.start).mock.calls;
    expect(calls[1][0].grantToken).toBe(grant);
    expect(calls[1][0].requestId).not.toBe(calls[0][0].requestId);
    expect(window.location.hash).toBe("");
    expect(screen.getByLabelText("Your phone number")).toBeTruthy();
  });

  it("recovers an expired SMS challenge in place without sending automatically", async () => {
    window.history.replaceState(null, "", `/demo/invite-1#grant=${grant}`);
    const challenge = {confirm: vi.fn().mockRejectedValue(new Error("auth/code-expired")),
      clear: vi.fn()};
    const api: SalesDemoApi = {preview: vi.fn().mockResolvedValue(preview),
      start: vi.fn(), getSession: vi.fn(), advance: vi.fn(),
      getSetup: vi.fn(), prepareSetup: vi.fn()};
    const auth: SalesDemoAuth = {watch: (callback) => {
      callback(null); return () => undefined;}, signInGoogle: vi.fn(),
    beginPhone: vi.fn().mockResolvedValue(challenge)};
    const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
    render(<QueryClientProvider client={client}><BrowserRouter><Routes>
      <Route path="/demo/:invitationId" element={<SalesDemoPage api={api} auth={auth} />} />
    </Routes></BrowserRouter></QueryClientProvider>);
    fireEvent.change(await screen.findByLabelText("Your phone number"),
      {target: {value: "+919876543210"}});
    fireEvent.click(screen.getByRole("button", {name: "Send verification code"}));
    fireEvent.change(await screen.findByLabelText("Verification code"),
      {target: {value: "123456"}});
    fireEvent.click(screen.getByRole("button", {name: "Verify phone"}));
    await screen.findByText(/That verification code could not be confirmed/);
    fireEvent.click(screen.getByRole("button", {name: "Change phone number"}));
    expect(challenge.clear).toHaveBeenCalledOnce();
    expect(auth.beginPhone).toHaveBeenCalledOnce();
    fireEvent.click(screen.getByRole("button", {name: "Send verification code"}));
    await waitFor(() => expect(auth.beginPhone).toHaveBeenCalledTimes(2));
    expect(api.start).not.toHaveBeenCalled();
    expect(window.location.hash).toBe("");
  });

  it("offers a signed-in host one button, and other accounts on request", async () => {
    renderCompleted(manualSetup);
    await screen.findByRole("button", {name: "Try a sample first"});
    expect(screen.queryByLabelText("Your phone number")).toBeNull();
    expect(screen.queryByRole("button", {name: "Use this Google account"})).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Use a different account"}));
    expect(screen.getByLabelText("Your phone number")).toBeTruthy();
    expect(screen.getByRole("button", {name: "Use this Google account"})).toBeTruthy();
  });

  it("puts the applicant's answers in front of the host's decision", async () => {
    const active: SalesDemoSession = {...completed, status: "active", step: "application", revision: 1,
      allowedActions: ["reviewApplication"], reply: {status: "none", template: "none"},
      application: {applicantName: "Aarav", request: "Example sign-up", review: "pending",
        answers: [{question: "Your level", answer: "New"}, {question: "Is anyone coming with you?", answer: "Just me."}]},
      guest: {status: "not_admitted", displayName: "Aarav"}};
    const api = renderCompleted(manualSetup);
    vi.mocked(api.start).mockResolvedValue(active);
    fireEvent.click(await screen.findByRole("button", {name: "Try a sample first"}));
    expect(await screen.findByRole("heading", {name: "Aarav, a made-up applicant"})).toBeTruthy();
    expect(screen.getByText("Your level")).toBeTruthy();
    expect(screen.getByText("Just me.")).toBeTruthy();
    expect(screen.getByText("Aarav is waiting for your decision.")).toBeTruthy();
    expect(screen.queryByText(/not admitted|Review:/u)).toBeNull();
    expect(screen.getByRole("button", {name: "Approve sample application"})).toBeTruthy();
  });

  it("shows manual handoff only after explicit completed-session review", async () => {
    const api = renderCompleted(manualSetup);
    fireEvent.click(await screen.findByRole("button", {name: "Try a sample first"}));
    expect(await screen.findByText(/That’s the sample/u)).toBeTruthy();
    // A session started before the sample had answers still says where it stands.
    expect(screen.getByText("Sample Applicant is in.")).toBeTruthy();
    expect(api.getSetup).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", {name: "Continue"}));
    expect(await screen.findByText("Meet the Catch team")).toBeTruthy();
    expect(screen.queryByRole("button", {name: "Add my form as a draft"})).toBeNull();
    expect(api.prepareSetup).not.toHaveBeenCalled();
  });

  it("preserves claim-required setup only explicitly before the protected claim entry", async () => {
    const api = renderCompleted({...templateSetup, status: "claim_required"});
    fireEvent.click(await screen.findByRole("button", {name: "Try a sample first"}));
    fireEvent.click(await screen.findByRole("button", {name: "Continue"}));
    expect(api.preserve).not.toHaveBeenCalled();
    expect(screen.queryByRole("link", {name: "Confirm it’s yours"})).toBeNull();
    fireEvent.click(await screen.findByRole("button", {name: "Continue to confirm it’s yours"}));
    const link = await screen.findByRole("link", {name: "Confirm it’s yours"});
    expect(link.getAttribute("href")).toBe(`/claim/?continuation=${"c".repeat(64)}`);
    expect(api.preserve).toHaveBeenCalledExactlyOnceWith({sessionId: "session-1", grantToken: grant});
    expect(api.prepareSetup).not.toHaveBeenCalled();
  });

  it("confirms a reviewed template and links to the Host Forms origin", async () => {
    vi.stubEnv("VITE_CONSUMER_APP_URL", brand.web.appOrigin);
    const api = renderCompleted(templateSetup);
    fireEvent.click(await screen.findByRole("button", {name: "Try a sample first"}));
    fireEvent.click(await screen.findByRole("button", {name: "Continue"}));
    expect(await screen.findByText(/Real host form/u)).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: "Add my form as a draft"}));
    expect(api.prepareSetup).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", {
      name: "Yes, add it as a draft"}));
    const link = await screen.findByRole("link", {name: "Or open it on the web"});
    expect(link.getAttribute("href")).toBe(
      `${brand.web.appOrigin}/#/host/audience/forms/demo_123?organizerId=organizer-1`);
    expect(api.prepareSetup).toHaveBeenCalledOnce();
  });
});

describe("Host Forms editor link", () => {
  afterEach(() => vi.unstubAllEnvs());
  it("names the organizer, and rejects arbitrary paths and unsafe origins", () => {
    vi.stubEnv("VITE_CONSUMER_APP_URL", brand.web.appOrigin);
    expect(salesDemoFormEditorUrl("https://example.com/x", "organizer-1")).toBeNull();
    expect(salesDemoFormEditorUrl("/host/audience/forms/demo_123", "organizer-1"))
      .toBe(`${brand.web.appOrigin}/#/host/audience/forms/demo_123?organizerId=organizer-1`);
    expect(salesDemoFormEditorUrl("/host/audience/forms/demo_123", null)).toBeNull();
    vi.stubEnv("VITE_CONSUMER_APP_URL", "https://evil.test/path");
    expect(salesDemoFormEditorUrl("/host/audience/forms/demo_123", "organizer-1")).toBeNull();
  });

  it("shows the host their own page and form, skips the sample on request, and hands off to the Host app", async () => {
    window.history.replaceState(null, "", `/demo/invite-1#grant=${grant}`);
    const ready: SalesDemoPreview = {...preview, ready: {
      organizer: {name: "Example Run Club", description: "Saturday runs by the lake.",
        cityName: "Example City", area: "Lakeside", instagramHandle: "example.runs",
        imageUrl: null, categoryLabel: "Run club"},
      form: {title: "Example sign-up", source: "imported", conditional: true, questions: [
        {label: "Your name", kind: "shortText", required: true, options: []},
        {label: "Your level", kind: "singleChoice", required: false, options: ["New", "Regular"]}]}}};
    const active: SalesDemoSession = {...completed, status: "active", step: "application", revision: 1,
      actionCount: 0, allowedActions: ["reviewApplication", "prepareReply", "admitGuest", "requestAssistance", "skipSample"],
      application: {...completed.application, review: "pending"}, reply: {status: "none", template: "none"},
      guest: {status: "not_admitted", displayName: "Sample Applicant"}};
    const skipped: SalesDemoSession = {...active, status: "completed", step: "complete", revision: 2, actionCount: 1};
    const importedSetup: SalesDemoSetup = {...manualSetup, status: "ready",
      plan: {mode: "imported", requirements: ["Check each question."], parserVersion: 1, materializerVersion: 1,
        form: {title: "Example sign-up", description: "", conditional: true, sections: []}}};
    const api: SalesDemoApi = {preview: vi.fn().mockResolvedValue(ready),
      start: vi.fn().mockResolvedValue(active), getSession: vi.fn().mockResolvedValue(skipped),
      advance: vi.fn().mockResolvedValue(skipped), getSetup: vi.fn().mockResolvedValue(importedSetup),
      prepareSetup: vi.fn().mockResolvedValue({...importedSetup, status: "prepared",
        formId: "demo_123", editorPath: "/host/audience/forms/demo_123"})};
    const auth: SalesDemoAuth = {watch: (callback) => {
      callback({uid: "user-one", email: null, emailVerified: false, phoneNumber: "+15555550100"});
      return () => undefined;}, signInGoogle: vi.fn(), beginPhone: vi.fn()};
    vi.stubEnv("VITE_CONSUMER_APP_URL", "https://app.example.test/");
    const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
    render(<QueryClientProvider client={client}><BrowserRouter><Routes>
      <Route path="/demo/:invitationId" element={<SalesDemoPage api={api} auth={auth} />} />
    </Routes></BrowserRouter></QueryClientProvider>);
    expect(await screen.findByRole("heading", {name: "Example Run Club is ready for you"})).toBeTruthy();
    expect(screen.getByText("Saturday runs by the lake.")).toBeTruthy();
    expect(screen.getByText("Your name (required)")).toBeTruthy();
    expect(screen.getByText("New · Regular")).toBeTruthy();
    expect(screen.queryByText("Sample workflow only. No real messages, charges or admission.")).toBeNull();
    expect(api.start).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", {name: "Set it up now"}));
    await waitFor(() => expect(api.getSetup).toHaveBeenCalledOnce());
    expect(api.advance).toHaveBeenCalledExactlyOnceWith(expect.objectContaining({action: "skipSample", expectedRevision: 1}));
    expect(await screen.findByText("Your form, rebuilt")).toBeTruthy();
    expect(screen.queryByText("The sample")).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Add my form as a draft"}));
    fireEvent.click(await screen.findByRole("button", {name: "Yes, add it as a draft"}));
    await waitFor(() => expect(api.prepareSetup).toHaveBeenCalledOnce());
    expect((await screen.findByRole("link", {name: "App Store"})).getAttribute("href")).toBe(brand.stores.host.ios);
    expect(screen.getByRole("link", {name: "Google Play"}).getAttribute("href")).toBe(brand.stores.host.android);
    expect(screen.getByRole("link", {name: "Or open it on the web"}).getAttribute("href"))
      .toBe("https://app.example.test/#/host/audience/forms/demo_123?organizerId=organizer-1");
  });
});
