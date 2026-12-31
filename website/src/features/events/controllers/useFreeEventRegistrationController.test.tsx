import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import type {PropsWithChildren} from "react";
import {act, cleanup, renderHook, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import type {User} from "../../../shared/firebase/firebase";
const api = vi.hoisted(() => ({register: vi.fn(), watch: vi.fn(), otp: vi.fn()}));
vi.mock("../../../shared/firebase/firebase", () => ({registerPublicEvent: api.register,
  watchPublicFormAuthState: api.watch, beginPublicEventPhoneVerification: api.otp}));
import {eventDetailCopy} from "../../../content/events";
import {bookingEmailCopy} from "@content/bookingEmail";
import {useFreeEventRegistrationController} from "./useFreeEventRegistrationController";
let auth: (user: User | null) => void;
const user = {uid: "one", phoneNumber: "+919000000001"} as User;
const submit = {preventDefault: vi.fn()} as unknown as React.FormEvent<HTMLFormElement>;
let client: QueryClient;
function wrapper({children}: PropsWithChildren) {
  return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
}
beforeEach(() => {
  client = new QueryClient({defaultOptions: {queries: {retry: false}}});
  vi.resetAllMocks();
  api.watch.mockImplementation((callback) => {auth = callback; callback(user); return vi.fn();});
  api.register.mockResolvedValue({eventId: "event1", attendeeId: "one", status: "registered"});
});
afterEach(cleanup);
it("registers an existing phone identity without another OTP and keeps consents optional", async () => {
  const {result} = renderHook(() => useFreeEventRegistrationController("event1"), {wrapper});
  act(() => result.current.setDisplayName("Guest"));
  await act(() => result.current.handleSubmit(submit));
  expect(result.current.stage).toBe("success");
  expect(api.otp).not.toHaveBeenCalled();
  expect(api.register.mock.calls[0][0].organizerUpdates).toMatchObject({sms: false, whatsapp: false});
});
it("sends the email a guest typed, and no email when the box is empty", async () => {
  const {result} = renderHook(() => useFreeEventRegistrationController("event1"), {wrapper});
  act(() => {result.current.setDisplayName("Guest"); result.current.setEmail("guest@example");});
  await act(() => result.current.handleSubmit(submit));
  expect(result.current.status).toEqual({message: bookingEmailCopy.invalid, tone: "is-error"});
  expect(api.register).not.toHaveBeenCalled();
  act(() => result.current.setEmail(" Guest@Example.test "));
  await act(() => result.current.handleSubmit(submit));
  expect(api.register.mock.calls[0][0].email).toBe("guest@example.test");
  cleanup();
  const empty = renderHook(() => useFreeEventRegistrationController("event1"), {wrapper});
  act(() => empty.result.current.setDisplayName("Guest"));
  await act(() => empty.result.current.handleSubmit(submit));
  expect("email" in api.register.mock.calls[1][0]).toBe(false);
});
it("asks for no email when the account already has a proven one", async () => {
  api.watch.mockImplementation((callback) => {auth = callback; callback({...user, email: "guest@example.test", emailVerified: true}); return vi.fn();});
  const {result} = renderHook(() => useFreeEventRegistrationController("event1"), {wrapper});
  expect(result.current.emailKnown).toBe(true);
});
it("discards an old account's registration response after sign-out", async () => {
  let resolve!: (value: unknown) => void;
  api.register.mockImplementation(() => new Promise((done) => {resolve = done;}));
  const {result} = renderHook(() => useFreeEventRegistrationController("event1"), {wrapper});
  act(() => result.current.setDisplayName("Guest"));
  let pending!: Promise<void>;
  act(() => {pending = result.current.handleSubmit(submit);});
  await waitFor(() => expect(api.register).toHaveBeenCalledOnce());
  act(() => auth(null));
  await act(async () => {resolve({eventId: "event1", attendeeId: "one", status: "registered"}); await pending;});
  expect(result.current.registeredScope).toBeNull();
  expect(result.current.stage).toBe("details");
});
it("tells the guest why the server refused", async () => {
  const reason = "Finish or cancel your current checkout before registering.";
  api.register.mockRejectedValue(Object.assign(new Error(reason), {code: "functions/failed-precondition"}));
  const {result} = renderHook(() => useFreeEventRegistrationController("event1"), {wrapper});
  act(() => result.current.setDisplayName("Guest"));
  await act(() => result.current.handleSubmit(submit));
  expect(result.current.status).toEqual({message: reason, tone: "is-error"});
});

const words = eventDetailCopy.hero.webRegistration;
/** A signed-out guest who has asked for a code. */
async function toCode(challenge: {confirm: () => Promise<User>; clear?: () => void}) {
  api.watch.mockImplementation((callback) => {auth = callback; callback(null); return vi.fn();});
  api.otp.mockResolvedValue({clear: vi.fn(), ...challenge});
  const {result} = renderHook(() => useFreeEventRegistrationController("event1"), {wrapper});
  act(() => {result.current.setDisplayName("Guest"); result.current.setPhoneNumber(user.phoneNumber!);});
  await act(() => result.current.handleSubmit(submit));
  expect(result.current).toMatchObject({stage: "code", resendIn: 60});
  act(() => result.current.setCode("123456"));
  return result;
}
it("registers once with the right code, staying busy until the booking answers", async () => {
  let booked!: (value: unknown) => void;
  api.register.mockImplementation(() => new Promise((done) => {booked = done;}));
  const result = await toCode({confirm: async () => {auth(user); return user;}});
  let first!: Promise<void>;
  await act(async () => {first = result.current.handleSubmit(submit); void result.current.handleSubmit(submit);});
  await waitFor(() => expect(api.register).toHaveBeenCalledOnce());
  expect(result.current.pending).toBe(true);
  await act(async () => {await result.current.handleSubmit(submit);});
  await act(async () => {booked({eventId: "event1", attendeeId: "one", status: "registered"}); await first;});
  expect(api.register).toHaveBeenCalledOnce();
  expect(result.current.stage).toBe("success");
});
it.each([
  ["auth/invalid-verification-code", words.invalidCode, {code: "123456", resendIn: 60}],
  ["auth/too-many-requests", words.tooManyRequests, {code: "123456", resendIn: 60}],
  ["auth/code-expired", words.verificationExpired, {code: "", resendIn: 0}],
])("keeps the code step after %s and never registers", async (code, message, state) => {
  const result = await toCode({confirm: vi.fn().mockRejectedValue(Object.assign(new Error("Firebase"), {code}))});
  await act(() => result.current.handleSubmit(submit));
  expect(result.current).toMatchObject({stage: "code", status: {message, tone: "is-error"}, ...state});
  expect(api.register).not.toHaveBeenCalled();
});
it("sends to a changed number and keeps the name", async () => {
  const clear = vi.fn();
  const result = await toCode({confirm: vi.fn(), clear});
  act(() => result.current.changePhone());
  expect(result.current).toMatchObject({stage: "details", displayName: "Guest", code: "", resendIn: 0});
  expect(clear).toHaveBeenCalledOnce();
  act(() => result.current.setPhoneNumber("+919000000002"));
  await act(() => result.current.handleSubmit(submit));
  expect(api.otp).toHaveBeenLastCalledWith("+919000000002", expect.any(String));
});
