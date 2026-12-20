import {brand} from "./brand.ts";

/** The step from a web page into the Host app, where a host keeps working. */
export const hostAppHandoffCopy = {
  title: `Finish in the ${brand.stores.hostAppName} app`,
  body: "Download the app and sign in with this same phone number or email. Your page and your draft form are already there.",
  appStore: "App Store",
  googlePlay: "Google Play",
  openOnWeb: "Or open it on the web",
} as const;

/** HostAppHandoff's words and links: both stores when they are live, and the web Forms editor when there is one. */
export function hostAppHandoffProps(webHref: string | null) {
  const stores = [
    brand.stores.host.ios ? {href: brand.stores.host.ios, label: hostAppHandoffCopy.appStore} : null,
    brand.stores.host.android ? {href: brand.stores.host.android, label: hostAppHandoffCopy.googlePlay} : null,
  ].flatMap((link) => link ? [{href: link.href, label: String(link.label)}] : []);
  return {title: hostAppHandoffCopy.title, body: hostAppHandoffCopy.body, stores,
    web: webHref ? {href: webHref, label: String(hostAppHandoffCopy.openOnWeb)} : null};
}
