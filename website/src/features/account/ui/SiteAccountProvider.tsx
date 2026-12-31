import {CatchButton, useCatchAdaptiveSheetAnchor} from "@catch/web-ui";
import dynamic from "next/dynamic";
import {startTransition, useEffect, useMemo, useState, type ReactNode} from "react";
import {signInCopy as copy} from "../../../content/account";
import {claimFirebaseConfigured} from "../../../shared/firebase/firebaseConfig";
import {SiteAccountActionProvider, type SiteAccountEntry} from "../../../shared/site";
import {useSiteAccountMenuController} from "../controllers/useSiteAccountMenuController";
import {readLocal, signedInHintKey, writeLocal} from "../model/signInModel";
import type {SignInSheet} from "./SignInSheet";

// Every page has the header, so its account parts load when they are used:
// the menu for a signed-in reader, the sheet when Sign in is pressed.
const SiteAccountMenu = dynamic(() => import("./SiteAccountMenu").then((m) => m.SiteAccountMenu));
type SheetComponent = typeof SignInSheet;

/** The sign-in sheet, loaded at the first press and kept from then on; `opening` until it has arrived. */
function usePressedSheet(open: boolean, onFailed: () => void) {
  const [Sheet, setSheet] = useState<SheetComponent | null>(null);
  useEffect(() => {
    if (!open || Sheet) return;
    let live = true;
    // A load that fails closes again, so the next press tries once more.
    import("./SignInSheet").then((module) => {if (live) setSheet(() => module.SignInSheet);}, () => {if (live) onFailed();});
    return () => {live = false;};
  }, [open, Sheet, onFailed]);
  return {Sheet, opening: open && !Sheet};
}

/**
 * The header's signed-out control: an outlined "Sign in" with a person icon,
 * last on the right where the avatar goes once signed in (approved 15 Nov).
 */
function HeaderSignInButton({onPressed, status}: {onPressed: () => void; status: "idle" | "loading"}) {
  return <CatchButton label={copy.headerSignIn} leadingIcon="person" onPressed={onPressed} size="sm" status={status} variant="secondary" />;
}

/**
 * The header's account entry, provided to the public header. Wide pages draw
 * it last on the right of the top bar, after the page's actions, in one slot
 * for both states. Signed out, "Sign in" opens the sheet, and the sign-in
 * dropdown hangs from it, lined up with its right edge; under 600px it joins
 * the phone menu. Signed in, wide pages draw the initials avatar that
 * opens the account menu, and phones get a Menu button carrying the avatar
 * that opens the same menu, with the links, as a sheet.
 * One state and one sheet serve both. The sheet loads at the first press and
 * stays mounted from then on while signed out, so a typed number survives
 * closing it. Firebase loads only for a reader this device has seen signed
 * in, so a first visit pays nothing for it; there is no entry until the
 * browser has decided.
 */
export function SiteAccountProvider({children}: {children: ReactNode}) {
  const [state, setState] = useState<"pending" | "signedOut" | "signedIn">("pending");
  const [watch, setWatch] = useState(false);
  const [open, setOpen] = useState(false);
  const {anchor, wrap} = useCatchAdaptiveSheetAnchor();
  const menu = useSiteAccountMenuController(state === "signedIn");
  const [close] = useState(() => () => setOpen(false));
  const {Sheet, opening} = usePressedSheet(open, close);
  useEffect(() => {
    // Transitions: an urgent update would make React drop the server's HTML of a part still loading, such as a phone field.
    startTransition(() => {
      if (readLocal(signedInHintKey) === "1") setWatch(true); else setState("signedOut");
    });
  }, []);
  useEffect(() => {
    if (!watch) return;
    let stop: () => void = () => undefined;
    let cancelled = false;
    void import("../../../shared/firebase/firebase").then(({watchWebsiteAccountAuthState}) => {
      if (cancelled) return;
      stop = watchWebsiteAccountAuthState((user) => {
        startTransition(() => setState(user ? "signedIn" : "signedOut"));
        writeLocal(signedInHintKey, user ? "1" : null);
      });
    }).catch(() => setState("signedOut"));
    return () => {cancelled = true; stop();};
  }, [watch]);
  const entry = useMemo<SiteAccountEntry | null>(() => {
    if (!claimFirebaseConfigured || state === "pending") return null;
    if (state === "signedIn") {
      return {bar: <SiteAccountMenu controller={menu} />,
        menu: {label: copy.headerAccount, href: "/account/"},
        phoneMenu: (links) => <SiteAccountMenu controller={menu} links={links} phone />};
    }
    return {bar: wrap(<HeaderSignInButton onPressed={() => setOpen((value) => !value)} status={opening ? "loading" : "idle"} />),
      menu: {label: copy.headerSignIn, onPressed: () => setOpen(true)}};
  }, [state, wrap, menu, opening]);
  return (
    <SiteAccountActionProvider value={entry}>
      {children}
      {Sheet && entry && state === "signedOut" ? <Sheet align="end" anchor={anchor} onClose={close}
        onSignedIn={() => setWatch(true)} open={open} /> : null}
    </SiteAccountActionProvider>
  );
}
