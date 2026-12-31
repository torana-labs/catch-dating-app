import {createContext, createElement, useContext, useMemo, type ReactNode} from "react";
import type {PublicEventPhoneVerification} from "../../../shared/firebase/firebase";

/**
 * What the one sign-in sheet sends a code through. The site's is Firebase
 * phone auth, loaded only when a code is sent; a story or test may answer
 * itself, so the sheet can be driven to the end in a real browser without
 * sending a text.
 */
export interface SignInClient {
  beginPhoneVerification: (phoneE164: string, recaptchaContainerId: string) => Promise<PublicEventPhoneVerification>;
}

const siteSignInClient: SignInClient = {
  beginPhoneVerification: async (phone, recaptchaContainerId) =>
    (await import("../../../shared/firebase/firebase")).beginWebsiteAccountPhoneVerification(phone, recaptchaContainerId),
};

const signInClientContext = createContext<Partial<SignInClient>>({});

/**
 * Gives the sign-in sheets inside `children` this client.
 *
 * @internal stories and tests sign in without Firebase
 */
export function provideSignInClient(client: Partial<SignInClient>, children: ReactNode): ReactNode {
  return createElement(signInClientContext.Provider, {value: client}, children);
}

/** The sign-in client in effect: the provided one, else the site's Firebase phone auth. */
export function useSignInClient(): SignInClient {
  const provided = useContext(signInClientContext);
  return useMemo(() => ({...siteSignInClient, ...provided}), [provided]);
}
