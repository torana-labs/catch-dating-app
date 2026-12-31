import {beforeEach, describe, expect, it, vi} from "vitest";

const mocks = vi.hoisted(() => ({
  confirmation: {confirm: vi.fn()},
  getAuth: vi.fn(() => ({name: "admin-auth"})),
  recaptchaClear: vi.fn(),
  recaptchaVerifier: vi.fn(),
  signInWithPhoneNumber: vi.fn(),
  signOut: vi.fn(),
  googleParameters: vi.fn(),
  googleProvider: {},
  signInWithPopup: vi.fn(),
}));

vi.mock("firebase/auth", () => ({
  getAuth: mocks.getAuth,
  RecaptchaVerifier: function RecaptchaVerifier(...args: unknown[]) {
    mocks.recaptchaVerifier(...args);
    return {clear: mocks.recaptchaClear};
  },
  signInWithPhoneNumber: mocks.signInWithPhoneNumber,
  signOut: mocks.signOut,
  GoogleAuthProvider: function GoogleAuthProvider() {
    return {...mocks.googleProvider, setCustomParameters: mocks.googleParameters};
  },
  signInWithPopup: mocks.signInWithPopup,
}));

vi.mock("./firebaseCore", () => ({
  firebaseApp: {name: "admin-app"},
  firebaseConfig: vi.fn(),
}));

import {
  auth,
  confirmPhoneSignInCode,
  requestPhoneSignInCode,
  resetPhoneSignIn,
  signOutAdmin,
  signInWithGoogleAdmin,
} from "./firebase";

describe("admin Firebase authentication", () => {
  beforeEach(() => {
    document.body.innerHTML = '<div id="admin-phone-recaptcha"></div>';
    resetPhoneSignIn();
    mocks.confirmation.confirm.mockReset();
    mocks.recaptchaClear.mockReset();
    mocks.recaptchaVerifier.mockReset();
    mocks.signInWithPhoneNumber.mockReset();
    mocks.signOut.mockReset();
  });

  it("uses an invisible reCAPTCHA verifier for phone OTP sign-in", async () => {
    mocks.signInWithPhoneNumber.mockResolvedValue(mocks.confirmation);

    await requestPhoneSignInCode("+919000000000");

    expect(mocks.recaptchaVerifier).toHaveBeenCalledWith(
      auth,
      expect.any(HTMLElement),
      {size: "invisible"}
    );
    expect(mocks.signInWithPhoneNumber).toHaveBeenCalledWith(
      auth,
      "+919000000000",
      expect.anything()
    );

    await confirmPhoneSignInCode("123456");

    expect(mocks.confirmation.confirm).toHaveBeenCalledWith("123456");
    expect(mocks.recaptchaClear).toHaveBeenCalledOnce();
  });

  it("clears the verifier when requesting an SMS code fails", async () => {
    const error = new Error("SMS unavailable");
    mocks.signInWithPhoneNumber.mockRejectedValue(error);

    await expect(requestPhoneSignInCode("+919000000000")).rejects.toBe(error);

    expect(mocks.recaptchaClear).toHaveBeenCalledOnce();
    await expect(confirmPhoneSignInCode("123456")).rejects.toThrow(
      "Request a phone verification code before continuing."
    );
  });

  it("does not restore a cancelled challenge when an older SMS request finishes", async () => {
    let resolve!: (value: typeof mocks.confirmation) => void;
    mocks.signInWithPhoneNumber.mockReturnValueOnce(new Promise((done) => {resolve = done;}));
    const request = requestPhoneSignInCode("+919000000000");
    const rejected = expect(request).rejects.toThrow("Phone verification was cancelled");
    resetPhoneSignIn();
    resolve(mocks.confirmation);
    await rejected;
    await expect(confirmPhoneSignInCode("123456")).rejects.toThrow("Request a phone verification code");
    expect(mocks.confirmation.confirm).not.toHaveBeenCalled();
  });

  it("an obsolete failure cannot clear a newer phone challenge", async () => {
    let reject!: (error: Error) => void;
    mocks.signInWithPhoneNumber.mockReturnValueOnce(new Promise((_done, fail) => {reject = fail;}));
    const old = requestPhoneSignInCode("+919000000000");
    const rejected = expect(old).rejects.toThrow("old request failed");
    mocks.signInWithPhoneNumber.mockResolvedValueOnce(mocks.confirmation);
    await requestPhoneSignInCode("+919000000001");
    reject(new Error("old request failed")); await rejected;
    await confirmPhoneSignInCode("123456");
    expect(mocks.confirmation.confirm).toHaveBeenCalledWith("123456");
  });

  it("gives a second code its own reCAPTCHA element and leaves none behind", async () => {
    mocks.signInWithPhoneNumber.mockResolvedValue(mocks.confirmation);
    await requestPhoneSignInCode("+919000000000");
    await requestPhoneSignInCode("+919000000000");
    const [first, second] = mocks.recaptchaVerifier.mock.calls.map(([, element]) => element as HTMLElement);
    expect(first).not.toBe(second);
    expect(document.getElementById("admin-phone-recaptcha")!.childElementCount).toBe(1);
    resetPhoneSignIn();
    expect(document.getElementById("admin-phone-recaptcha")!.childElementCount).toBe(0);
  });

  it("clears pending phone verification before signing out", async () => {
    mocks.signInWithPhoneNumber.mockResolvedValue(mocks.confirmation);
    await requestPhoneSignInCode("+919000000000");

    await signOutAdmin();

    expect(mocks.recaptchaClear).toHaveBeenCalledOnce();
    expect(mocks.signOut).toHaveBeenCalledWith(auth);
  });

  it("uses the same Firebase Auth and Google account selection without granting roles", async () => {
    await signInWithGoogleAdmin();
    expect(mocks.googleParameters).toHaveBeenCalledWith({prompt: "select_account"});
    expect(mocks.signInWithPopup).toHaveBeenCalledWith(auth,
      expect.objectContaining({setCustomParameters: mocks.googleParameters}));
  });
});
