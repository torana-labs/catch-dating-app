import {errorText} from "../../../shared/errors/errorText";
import {CatchButton, CatchField, CatchFlowLayout, CatchForm, CatchGroundCard, CatchLoadingIndicator, CatchStack, CatchSurface, CatchText} from "@catch/web-ui";
import type {ReactNode} from "react";
import {continuationCopy} from "../../../content/salesDemoContinuation";
import {hostAppHandoffProps} from "../../../content/hostAppHandoff";
import {claimAccountLinkingErrorMessage} from "../../../shared/auth/claimAccountLinking";
import {useEffect, useRef, useState} from "react";
import {invokeSalesDemoCallable} from "../../../shared/firebase/firebase";
import {HostAppHandoff, PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {claimContactValidationMessage, claimRoleOptions, parseProofUrls,
  type ClaimRole} from "../model/claimModel";
import {useClaimRequestMutation} from "../controllers/useClaimRequestMutation";
import {type SalesDemoAuth, type SalesDemoPhoneChallenge, websiteSalesDemoAuth} from "../../../shared/auth/salesDemoAuth";
import type {SalesDemoContinuation, SalesDemoContinuationApi} from "../../../shared/domain/salesDemoHandoff";
import {salesDemoFormEditorUrl} from "../../../shared/domain/salesDemoHandoff";
import {useDemoContinuationController} from "../controllers/useDemoContinuationController";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {activePhoneCountry} from "@content/markets";
import {phoneFieldCopy} from "@content/phoneField";

const continuationApi: SalesDemoContinuationApi = {
  get: (input) => invokeSalesDemoCallable("getSalesDemoContinuation", input),
  prepare: (input) => invokeSalesDemoCallable("prepareSalesDemoContinuationForm", input),
};
/** A paragraph of the flow. */
function Line({children, status = false}: {children: ReactNode; status?: boolean}) {
  return <CatchText as="p" role={status ? "status" : undefined} variant="body">{children}</CatchText>;
}

/** A step of the flow in its own outlined card, under its title. */
function Step({children, title}: {children: ReactNode; title: string}) {
  return <CatchGroundCard as="section" ground="white" outlined>
    <CatchStack gap={12}><CatchText as="h2" variant="title-row">{title}</CatchText>{children}</CatchStack>
  </CatchGroundCard>;
}

/** The busy indicator beside what the page is checking. */
function Checking({label}: {label: string}) {
  return <CatchStack align="center" direction="row" gap={12}>
    <CatchLoadingIndicator /><CatchText role="status" tone="secondary" variant="body">{label}</CatchText>
  </CatchStack>;
}

/** A failure line. */
function Problem({message}: {message: string}) {
  return <CatchText aria-live="polite" as="p" role="status" tone="danger" variant="body-small">{message}</CatchText>;
}

export function DemoContinuationWorkspace({continuationId, api = continuationApi, auth = websiteSalesDemoAuth}: {
  continuationId: string; api?: SalesDemoContinuationApi; auth?: SalesDemoAuth;
}) {
  return <ContinuationWorkspace key={continuationId} continuationId={continuationId} api={api} auth={auth} />;
}

function ContinuationWorkspace({continuationId, api, auth}: {
  continuationId: string; api: SalesDemoContinuationApi; auth: SalesDemoAuth;
}) {
  const c = useDemoContinuationController(continuationId, api, auth);
  const [authError, setAuthError] = useState("");
  const [signingIn, setSigningIn] = useState(false);
  const [phone, setPhone] = useState("");
  const [code, setCode] = useState("");
  const [challenge, setChallenge] = useState<SalesDemoPhoneChallenge | null>(null);
  useEffect(() => () => challenge?.clear(), [challenge]);
  const verifyPhone = async () => {
    if (signingIn) return;
    setSigningIn(true); setAuthError("");
    try {
      if (challenge) {
        await challenge.confirm(code.trim()); setChallenge(null); setCode(""); setPhone("");
      } else setChallenge(await auth.beginPhone(catchPhoneE164(phone, activePhoneCountry) ?? phone.trim(), "continuation-recaptcha"));
    } catch (error) {setAuthError(claimAccountLinkingErrorMessage(error, continuationCopy.restartContact));}
    finally {setSigningIn(false);}
  };
  const validId = /^[a-f0-9]{64}$/u.test(continuationId);
  const signIn = async () => {
    if (signingIn) return;
    setSigningIn(true); setAuthError("");
    try {await auth.signInGoogle();}
    catch (error) {setAuthError(claimAccountLinkingErrorMessage(error, continuationCopy.signInPrompt));}
    finally {setSigningIn(false);}
  };
  const verification = <CatchStack gap={12}>
    <CatchStack align="start"><CatchButton label={c.viewer ? continuationCopy.verifyGoogle : continuationCopy.continueGoogle}
      onPressed={signingIn ? null : () => void signIn()} /></CatchStack>
    <CatchField
      recipe="phone"
      copy={phoneFieldCopy}
      countryCode={activePhoneCountry}
      id="continuation-login-phone"
      title={continuationCopy.invitedPhone}
      value={phone}
      inputMode={signingIn || Boolean(challenge) ? "inactive" : "editable"}
      onChanged={(value) => setPhone(value)}
    />
    <CatchStack id="continuation-recaptcha" />
    {challenge ? <CatchField
      recipe="input"
      id="continuation-login-code"
      title={continuationCopy.verificationCode}
      value={code}
      autoComplete="one-time-code"
      inputMode={signingIn ? "inactive" : "editable"}
      onChanged={(value) => setCode(value)}
      keyboardType="number"
    /> : null}
    <CatchStack direction="row" gap={8} wrap>
      <CatchButton label={challenge ? continuationCopy.verifyPhone : continuationCopy.sendCode}
        onPressed={signingIn || (challenge ? !code.trim() : catchPhoneE164(phone, activePhoneCountry) === null) ?
          null : () => void verifyPhone()} variant="secondary" />
      {challenge ? <CatchButton label={continuationCopy.restartPhone}
        onPressed={signingIn ? null : () => {setChallenge(null); setCode("");}} variant="secondary" /> : null}
      {c.viewer && auth.signOut ? <CatchButton label={continuationCopy.signOut}
        onPressed={signingIn || c.pending ? null : () => void (async () => {
          setChallenge(null); setCode(""); setAuthError(""); await auth.signOut?.();
        })()} variant="quiet" /> : null}
    </CatchStack>
  </CatchStack>;
  // Finishing a demo setup is a one-job flow: the host bar without the footer's help band.
  return <><PublicSiteHeader variant="host" /><WebsitePageMain>
    <CatchFlowLayout kicker={continuationCopy.kicker} lead={continuationCopy.body}
      title={continuationCopy.title}>
      <CatchStack gap={16}>
      {!validId ? <Line>{continuationCopy.invalidLink}</Line> : !c.authReady ?
        <Checking label={continuationCopy.checkingAccount} /> : !c.viewer ? <>
          <Line>{continuationCopy.signInPrompt}</Line>
          {verification}
        </> : c.query.isError ? <>
          <Line>{continuationCopy.accessChanged}</Line>
          {verification}
          <CatchStack align="start"><CatchButton label={continuationCopy.checkAccess} onPressed={() => void c.query.refetch()} /></CatchStack>
        </> : !c.current ? <Checking label={continuationCopy.checkingSetup} /> : <>
          <CatchText as="h2" variant="section-title">{c.current.organizer.name}</CatchText>
          <Step title={continuationCopy.sameAccount}>
            <Line>{continuationCopy.linkPhone}</Line>
            {verification}
            <CatchStack align="start"><CatchButton href="/download/" label={continuationCopy.openCatch} variant="secondary" /></CatchStack>
          </Step>
          <Line>{continuationCopy.availableUntil(new Date(c.current.expiresAt).toLocaleString())}</Line>
          {c.current.setup.status === "claim_required" && c.current.organizer.claimState === "claimPending" ?
            <Line status>{continuationCopy.claimPending}</Line> : null}
          {c.current.setup.status === "claim_required" && ["claimed", "verified"].includes(c.current.organizer.claimState) ?
            <Line>{continuationCopy.hasOwner}</Line> : null}
          {c.current.setup.status === "claim_required" && c.current.organizer.claimState === "unclaimed" ?
            <ContinuationClaim key={`${continuationId}:${c.current.organizer.organizerId}:${c.viewer.uid}:${c.authEpoch}`} view={c.current}
              email={c.viewer.email} phone={c.viewer.phoneNumber} /> : null}
          {c.current.setup.status === "manual_setup" ? <Line>{continuationCopy.manualReview}</Line> : null}
          {c.current.setup.status === "ready" ? <>
            <Line>{continuationCopy.prepareGuidance}</Line>
            <CatchStack as="ul" gap={4}>{c.current.setup.plan.requirements.map((item, index) =>
              <CatchSurface as="li" block="plain" key={index}><CatchText variant="body">{item}</CatchText></CatchSurface>)}</CatchStack>
            <CatchStack align="start"><CatchButton label={continuationCopy.prepareDraft} onPressed={c.pending ? null : () => void c.prepare()} /></CatchStack>
          </> : null}
          {c.current.setup.status === "prepared" ? <>
            <Line>{continuationCopy.prepared}</Line>
            <HostAppHandoff {...hostAppHandoffProps(salesDemoFormEditorUrl(c.current.setup.editorPath, c.current.setup.organizerId))} />
          </> : null}
          <CatchStack align="start"><CatchButton label={continuationCopy.checkStatus}
            onPressed={c.pending ? null : () => void c.query.refetch()} variant="secondary" /></CatchStack>
        </>}
      {c.notice || authError ? <Problem message={c.notice || authError} /> : null}
      </CatchStack>
    </CatchFlowLayout>
  </WebsitePageMain><PublicSiteFooter helpBand={false} variant="host" /></>;
}

function ContinuationClaim({view, email, phone}: {
  view: SalesDemoContinuation; email: string | null; phone: string | null;
}) {
  const [name, setName] = useState("");
  const [role, setRole] = useState<ClaimRole>("owner");
  const [businessEmail, setEmail] = useState(email ?? "");
  const [businessPhone, setPhone] = useState(phone ?? "");
  const [proof, setProof] = useState("");
  const [message, setMessage] = useState("");
  const [notice, setNotice] = useState("");
  const [requestId, setRequestId] = useState<string | null>(null);
  const locked = useRef(false);
  const claim = useClaimRequestMutation(view.organizer.organizerId);
  return <Step title={continuationCopy.requestControl}>
    <Line>{continuationCopy.ownershipGuidance}</Line>
    {requestId ? <Line status>{continuationCopy.awaitingReview(requestId)}</Line> :
      <CatchForm onSubmit={async (event) => {
        event.preventDefault(); if (locked.current) return;
        const proofUrls = parseProofUrls(proof);
        const validation = claimContactValidationMessage({requesterName: name, requesterRole: role,
          businessEmail: businessEmail.trim() || null, businessPhone: businessPhone.trim() || null, parsedProofUrls: proofUrls});
        if (validation) {setNotice(validation); return;}
        locked.current = true; setNotice("");
        try {
          const result = await claim.mutateAsync({organizerId: view.organizer.organizerId,
            requesterName: name.trim(), requesterRole: role, businessEmail: businessEmail.trim() || null,
            businessPhone: businessPhone.trim() || null, proofUrls, message: message.trim() || null});
          setRequestId(result.requestId);
        } catch (error) {setNotice(errorText(error, continuationCopy.retryRequest));}
        finally {locked.current = false;}
      }}>
        <CatchStack gap={12}>
        <CatchField
          recipe="input"
          id="continuation-name"
          title={continuationCopy.yourName}
          value={name}
          maxLength={120}
          inputMode={claim.isPending ? "inactive" : "editable"}
          onChanged={(value) => setName(value)}
        />
        <CatchField
          recipe="select"
          id="continuation-role"
          title={continuationCopy.yourRole}
          values={claimRoleOptions.filter((item) => ["owner", "founder"].includes(item.value))}
          itemLabelBuilder={(item) => item.label}
          itemValueBuilder={(item) => item.value}
          value={claimRoleOptions.find((item) => item.value === role) ?? null}
          inputMode={claim.isPending ? "inactive" : "editable"}
          onChanged={(item) => {
            if (item) setRole(item.value as ClaimRole);
          }}
        />
        <CatchField
          recipe="input"
          id="continuation-email"
          title={continuationCopy.businessEmail}
          value={businessEmail}
          maxLength={320}
          inputMode={claim.isPending ? "inactive" : "editable"}
          onChanged={(value) => setEmail(value)}
          keyboardType="emailAddress"
        />
        <CatchField
          recipe="input"
          id="continuation-phone"
          title={continuationCopy.businessPhone}
          value={businessPhone}
          maxLength={32}
          inputMode={claim.isPending ? "inactive" : "editable"}
          onChanged={(value) => setPhone(value)}
          keyboardType="phone"
        />
        <CatchField
          recipe="input"
          id="continuation-proof"
          title={continuationCopy.proofLinks}
          value={proof}
          inputMode={claim.isPending ? "inactive" : "editable"}
          onChanged={(value) => setProof(value)}
          maxLines={null}
        />
        <CatchField
          recipe="input"
          id="continuation-context"
          title={continuationCopy.ownershipContext}
          value={message}
          maxLength={1000}
          inputMode={claim.isPending ? "inactive" : "editable"}
          onChanged={(value) => setMessage(value)}
          maxLines={null}
        />
        <CatchStack align="start"><CatchButton label={continuationCopy.submitClaim} onPressed={() => undefined}
          status={claim.isPending ? "loading" : "idle"} type="submit" /></CatchStack>
        </CatchStack>
      </CatchForm>}
    {notice ? <Problem message={notice} /> : null}
  </Step>;
}
