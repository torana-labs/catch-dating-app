import {CatchAdaptiveSheet, CatchButton, CatchPhoneCodeStep, CatchStack, CatchText, useCatchAdaptiveSheetAnchor} from "@catch/web-ui";
import {TermsLine} from "./TermsLine";
import {claimFirebaseConfigured} from "../../../shared/firebase/firebaseConfig";
import {useEffect, useMemo, useState, type ReactNode, type RefObject} from "react";
import {signInCopy as copy} from "../../../content/account";
import {SiteAccountActionProvider, type SiteAccountEntry} from "../../../shared/site";
import {readLocal, signedInHintKey, writeLocal} from "../model/signInModel";
import {SiteAccountMenu} from "./SiteAccountMenu";
import {useSignInSheetController, type SignInSheetController} from "../controllers/useSignInSheetController";
import {useSiteAccountMenuController} from "../controllers/useSiteAccountMenuController";
import {phoneCodeCopy, phoneStepField} from "@content/phoneField";

/**
 * The one sign-in sheet, as in the apps: a phone number, then a six-digit
 * code. It opens from the header and inline at the moment of need (follow,
 * book, review, claim) and never stands in front of browsing. On phones it
 * is a bottom sheet; at 900px and wider it drops down, 380px, under the
 * control that opened it. The number stays until sign-in finishes.
 */
function SignInSheet({open, onClose, onSignedIn, anchor, align, trigger}: {
  open: boolean;
  onClose: () => void;
  onSignedIn?: () => void;
  /** The control the wide dropdown hangs from, when it is drawn elsewhere. */
  anchor?: RefObject<HTMLElement | null>;
  /** Which edge of that control the dropdown lines up with: end for the header's right-hand Sign in. */
  align?: "start" | "end";
  /** The control that opens it, drawn in place. */
  trigger?: ReactNode;
}) {
  const sheet = useSignInSheetController({onSignedIn: () => {onSignedIn?.(); onClose();}});
  return <SignInSheetView align={align} anchor={anchor} onClose={() => {sheet.reset(); onClose();}} open={open} sheet={sheet} trigger={trigger} />;
}

export function SignInSheetView({open, onClose, sheet, anchor, align, trigger}: {
  open: boolean;
  onClose: () => void;
  sheet: SignInSheetController;
  anchor?: RefObject<HTMLElement | null>;
  align?: "start" | "end";
  trigger?: ReactNode;
}) {
  return (
    <CatchAdaptiveSheet align={align} anchor={anchor} closeLabel={copy.close} onClose={onClose} open={open} subtitle={copy.subtitle} title={copy.title}
      trigger={trigger} wide="dropdown" width={380}>
      <CatchPhoneCodeStep
        {...phoneStepField}
        boxed
        footer={sheet.stage === "code" ? null : <TermsLine />}
        code={sheet.code}
        copy={{...phoneCodeCopy, phone: copy.phone, phoneHint: copy.phoneHint, send: copy.sendCode, code: copy.code, verify: copy.verify}}
        error={sheet.status.tone === "is-error" ? sheet.status.message : null}
        message={sheet.status.message}
        onChangeNumber={sheet.changePhone}
        onCodeChanged={sheet.setCode}
        onPhoneChanged={sheet.setPhone}
        onResend={() => void sheet.resend()}
        onSend={(event) => void sheet.sendCode(event)}
        onVerify={(event) => void sheet.verify(event)}
        pending={sheet.pending}
        phone={sheet.phone}
        recaptchaId={sheet.recaptchaId}
        resendIn={sheet.resendIn}
        step={sheet.stage === "code" ? "code" : "phone"}
      />
    </CatchAdaptiveSheet>
  );
}

/**
 * A quiet "Sign in" that opens the sheet in place: the header, the review
 * form and the inline account step use it. `label` names the button.
 */
export function SignInButton({label = copy.headerSignIn, onSignedIn, size = "sm", variant = "quiet"}: {
  label?: string;
  onSignedIn?: () => void;
  size?: "sm" | "md" | "lg";
  variant?: "quiet" | "secondary" | "primary";
}) {
  const [open, setOpen] = useState(false);
  return <SignInSheet onClose={() => setOpen(false)} onSignedIn={onSignedIn} open={open}
    trigger={<CatchButton label={label} onPressed={() => setOpen((value) => !value)} size={size} variant={variant} />} />;
}

/**
 * The header's signed-out control: an outlined "Sign in" with a person icon,
 * last on the right where the avatar goes once signed in (approved 15 Nov).
 */
function HeaderSignInButton({onPressed}: {onPressed: () => void}) {
  return <CatchButton label={copy.headerSignIn} leadingIcon="person" onPressed={onPressed} size="sm" variant="secondary" />;
}

/**
 * The header's account entry, provided to the public header. Wide pages draw
 * it last on the right of the top bar, after the page's actions, in one slot
 * for both states. Signed out, "Sign in" opens the sheet, and the sign-in
 * dropdown hangs from it, lined up with its right edge; under 600px it joins
 * the phone menu. Signed in, wide pages draw the initials avatar that
 * opens the account menu, and phones get a Menu button carrying the avatar
 * that opens the same menu, with the links, as a sheet.
 * One state and one sheet serve both, and the sheet stays mounted while
 * signed out so a typed number survives closing it. Firebase loads only for
 * a reader this device has seen signed in, so a first visit pays nothing for
 * it; there is no entry until the browser has decided.
 */
export function SiteAccountProvider({children}: {children: ReactNode}) {
  const [state, setState] = useState<"pending" | "signedOut" | "signedIn">("pending");
  const [watch, setWatch] = useState(false);
  const [open, setOpen] = useState(false);
  const {anchor, wrap} = useCatchAdaptiveSheetAnchor();
  const menu = useSiteAccountMenuController(state === "signedIn");
  useEffect(() => {
    if (readLocal(signedInHintKey) === "1") setWatch(true); else setState("signedOut");
  }, []);
  useEffect(() => {
    if (!watch) return;
    let stop: () => void = () => undefined;
    let cancelled = false;
    void import("../../../shared/firebase/firebase").then(({watchWebsiteAccountAuthState}) => {
      if (cancelled) return;
      stop = watchWebsiteAccountAuthState((user) => {
        setState(user ? "signedIn" : "signedOut");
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
    return {bar: wrap(<HeaderSignInButton onPressed={() => setOpen((value) => !value)} />),
      menu: {label: copy.headerSignIn, onPressed: () => setOpen(true)}};
  }, [state, wrap, menu]);
  return (
    <SiteAccountActionProvider value={entry}>
      {children}
      {entry && state === "signedOut" ? <SignInSheet align="end" anchor={anchor} onClose={() => setOpen(false)}
        onSignedIn={() => setWatch(true)} open={open} /> : null}
    </SiteAccountActionProvider>
  );
}

/**
 * An optional sign-in at the moment of need, such as the review form: it
 * never blocks the action, it only says what signing in adds. A signed-in
 * reader sees `signedInNote` instead.
 */
export function SignInPrompt({note = copy.reviewPrompt, signedInNote = copy.reviewSignedIn}: {note?: string; signedInNote?: string}) {
  const [signedIn, setSignedIn] = useState<boolean | null>(null);
  useEffect(() => {
    if (!claimFirebaseConfigured) return;
    let stop: () => void = () => undefined;
    let cancelled = false;
    void import("../../../shared/firebase/firebase").then(({watchWebsiteAccountAuthState}) => {
      if (!cancelled) stop = watchWebsiteAccountAuthState((user) => setSignedIn(Boolean(user)));
    }).catch(() => setSignedIn(false));
    return () => {cancelled = true; stop();};
  }, []);
  if (signedIn === null) return null;
  if (signedIn) return <CatchText as="p" tone="secondary" variant="body-small">{signedInNote}</CatchText>;
  return (
    <CatchStack align="center" direction="row" gap={8} wrap>
      <CatchText as="p" tone="secondary" variant="body-small">{note}</CatchText>
      <SignInButton />
    </CatchStack>
  );
}
