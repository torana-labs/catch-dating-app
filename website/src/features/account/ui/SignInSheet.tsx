import {CatchAdaptiveSheet, CatchButton, CatchField, CatchForm, CatchIndexRow, CatchSection, CatchStack, CatchText} from "@catch/web-ui";
import {TermsLine} from "./TermsLine";
import {interpolateContent as fill} from "@content/interpolate";
import {claimFirebaseConfigured} from "../../../shared/firebase/firebaseConfig";
import {useEffect, useState, type ReactNode, type RefObject} from "react";
import {signInCopy as copy} from "../../../content/account";
import {useSignInSheetController, type SignInSheetController} from "../controllers/useSignInSheetController";
import {phoneFieldCopy} from "@content/phoneField";
import {activePhoneCountry} from "@content/markets";

const noop = () => undefined;
/** 0:28: minutes and two-digit seconds, as the apps count down. */
const countdown = (seconds: number) => `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;

/**
 * The one sign-in sheet, as in the apps: a phone number, then a six-digit
 * code. It opens from the header and inline at the moment of need (follow,
 * book, review, claim) and never stands in front of browsing. On phones it
 * is a bottom sheet; at 900px and wider it drops down, 380px, under the
 * control that opened it. The number stays until sign-in finishes.
 */
export function SignInSheet({open, onClose, onSignedIn, anchor, align, trigger}: {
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
      <CatchStack gap={12}>
        <SignInSteps sheet={sheet} />
        <CatchText as="p" role="status" tone={sheet.status.tone === "is-error" ? "danger" : "secondary"} variant="body-small">
          {sheet.status.message}
        </CatchText>
        <CatchStack id={sheet.recaptchaId} />
      </CatchStack>
    </CatchAdaptiveSheet>
  );
}

function SignInSteps({sheet}: {sheet: SignInSheetController}) {
  const busy = sheet.pending ? "loading" : "idle";
  if (sheet.stage === "code") {
    return (
      <CatchForm data-fields="boxed" noValidate onSubmit={sheet.verify} pending={sheet.pending}>
        <CatchStack gap={12}>
          <CatchSection container="tile">
            <CatchIndexRow density="compact" subtitle={copy.lockedPhone} title={sheet.phone}
              trailing={<CatchButton label={copy.changePhone} onPressed={sheet.pending ? null : sheet.changePhone}
                semanticsLabel={copy.changePhoneLabel} size="sm" variant="quiet" />} />
          </CatchSection>
          <CatchField autoComplete="one-time-code" inputMode={sheet.pending ? "inactive" : "editable"} keyboardType="number"
            onChanged={sheet.setCode} recipe="input" title={copy.code} value={sheet.code} />
          <CatchButton fullWidth label={copy.verify} onPressed={noop} status={busy} type="submit" />
          {sheet.resendIn > 0 ? (
            <CatchText align="center" as="p" tone="secondary" variant="body-small">{fill(copy.resendIn, {time: countdown(sheet.resendIn)})}</CatchText>
          ) : (
            <CatchStack align="center">
              <CatchButton label={copy.resend} onPressed={sheet.pending ? null : () => void sheet.resend()} size="sm" variant="quiet" />
            </CatchStack>
          )}
        </CatchStack>
      </CatchForm>
    );
  }
  return (
    <CatchForm data-fields="boxed" noValidate onSubmit={sheet.sendCode} pending={sheet.pending}>
      <CatchStack gap={12}>
        <CatchField copy={phoneFieldCopy} countryCode={activePhoneCountry} inputMode={sheet.pending ? "inactive" : "editable"}
          inputHint={copy.phoneHint} onChanged={sheet.setPhone} recipe="phone" title={copy.phone} value={sheet.phone} />
        <CatchButton fullWidth label={copy.sendCode} onPressed={noop} status={busy} type="submit" />
        <TermsLine />
      </CatchStack>
    </CatchForm>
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
