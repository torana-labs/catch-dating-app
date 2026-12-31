/**
 * Where hosts open the Host app in a browser. This is the one setting for
 * "Open in your browser", the "Sign in" link for existing hosts and every
 * link from Your organizer into the Host app: while it is null, none of them
 * shows. Set it to `https://hosts.${brand.web.domain}` once that address is
 * attached and a phone code signs in there
 * (docs/release_operations.md, "Switch on the Host app in a browser").
 */
export const hostWebAppOrigin: string | null = null;

/** One screen of the Host app in a browser, or null while it isn't offered. The app keeps its screens after "#". */
export function hostWebAppHref(screen: `/${string}` = "/", origin: string | null = hostWebAppOrigin): string | null {
  if (!origin) return null;
  return screen === "/" ? `${origin}/` : `${origin}/#${screen}`;
}
