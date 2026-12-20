import {brand} from "./brand.ts";

/** The step from a web page into the Host app, where a host keeps working. */
export const hostAppHandoffCopy = {
  title: `Finish in the ${brand.stores.hostAppName} app`,
  body: "Download the app and sign in with this same phone number or email. Your page and your draft form are already there.",
  appStore: "App Store",
  googlePlay: "Google Play",
  openOnWeb: "Or open it on the web",
} as const;

export const hostAppStoreLinks = brand.stores.host;
