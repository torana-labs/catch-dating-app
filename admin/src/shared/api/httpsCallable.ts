import {httpsCallable as firebaseHttpsCallable, type Functions} from "firebase/functions";

import {withoutEmptyFields} from "@catch/web-config/firebase";

/** Every Admin call to a Function starts here; lint refuses Firebase's own. */
export function httpsCallable<Request, Response>(functions: Functions, name: string) {
  const callable = firebaseHttpsCallable<Request, Response>(functions, name);
  return (payload: Request) => callable(withoutEmptyFields(payload));
}
