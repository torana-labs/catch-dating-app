import {
  CatchBadge,
  CatchButton,
  CatchCheckboxInput,
  CatchGroundCard,
  CatchPhoneCodeStep,
  CatchProfileHeader,
  CatchQrCode,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import type {ReactNode} from "react";
import {organizerPageCopy as copy} from "../../../../../content/organizerPage";
import {ownerViewCopy} from "../../../../../content/ownerView";
import {renderAccountForm} from "../../../../account/ui/accountForm";
import type {OrganizerPageController} from "../../../controllers/useOrganizerPageController";
import {phoneCodeCopy, phoneStepField} from "@content/phoneField";

/**
 * Who they are: the cover, or their format's color with the heading in it,
 * then the logo, what they are and where, the name with its verified seal, an
 * unclaimed page's tag with Claim and Report or remove under it, the
 * women-led label, their own line, and one line of numbers that each have
 * data behind them. [actions] stand across from it, under it on a phone.
 */
export function OrganizerIdentitySection({actions, controller}: {actions: ReactNode; controller: OrganizerPageController}) {
  const {view} = controller;
  const {header} = view;
  const tagActions = header.tagActions ? (
    <CatchStack align="center" direction="row" gap={16} wrap>
      {header.tagActions.claim ? (
        <CatchButton href={header.tagActions.claim.href} label={header.tagActions.claim.label} onPressed={controller.openClaim}
          size="sm" variant="secondary" />
      ) : null}
      <CatchButton href={header.tagActions.report.href} label={header.tagActions.report.label} recipe="text" tone="neutral" />
    </CatchStack>
  ) : null;
  const labels = header.labels.length ? (
    <CatchStack direction="row" gap={8} wrap>
      {header.labels.map((label) => <CatchBadge key={label} label={label} size="md" tone="brand" />)}
    </CatchStack>
  ) : null;
  return (
    <CatchProfileHeader
      actions={actions}
      badges={tagActions || labels ? <CatchStack gap={8}>{tagActions}{labels}</CatchStack> : undefined}
      coverAlt={header.coverUrl ? header.coverAlt ?? copy.coverAlt(view.name) : undefined}
      coverGround={header.accent}
      coverUrl={header.coverUrl}
      headline={header.headline ?? undefined}
      kicker={header.kicker}
      layout="hero"
      logoUrl={header.logoUrl}
      monogram={header.monogram}
      name={view.name}
      stats={header.stats}
      tag={header.tag}
      verifiedLabel={header.verified ? copy.verifiedLabel : undefined}
    />
  );
}

/**
 * Follow and Share, with how following by phone works. The organizer's own
 * team gets Message followers in Follow's place.
 */
export function OrganizerFollowActions({controller, messageFollowers}: {
  controller: OrganizerPageController;
  messageFollowers?: () => void;
}) {
  const {follow, share} = controller;
  return (
    <CatchStack gap={8}>
      <CatchStack direction="row" equal gap={8}>
        {messageFollowers ? <CatchButton fill label={ownerViewCopy.followers.pageAction} onPressed={messageFollowers} /> : <CatchButton
          fill
          label={follow.following ? copy.following : copy.follow}
          leadingIcon={follow.following ? "check" : undefined}
          onPressed={follow.press}
          status={follow.pending ? "loading" : "idle"}
          variant={follow.following ? "secondary" : "primary"}
        />}
        <CatchButton fill label={copy.share} leadingIcon="share" onPressed={share.toggle} variant="secondary" />
      </CatchStack>
      {messageFollowers || follow.byPhone ? (
        <CatchText as="p" tone="secondary" variant="body-small">{messageFollowers ? ownerViewCopy.followers.pageNote : copy.followNote}</CatchText>
      ) : null}
    </CatchStack>
  );
}

/**
 * What Follow and Share open, at the top of the rail: the phone follow
 * sheet (or the account step), a follow error, and the share card with its
 * QR code. Nothing while both are closed. The line on following by phone
 * sits under the buttons in the hero.
 */
export function OrganizerFollowPanels({controller}: {controller: OrganizerPageController}) {
  const {follow, share, view} = controller;
  if (!follow.phone && !follow.account && !follow.error && !share.open) return null;
  return (
    <CatchStack gap={12}>
      {follow.phone ? <OrganizerFollowSheet error={follow.error} name={view.name} phone={follow.phone} /> : null}
      {follow.account ? <CatchGroundCard><CatchStack gap={12}>{renderAccountForm(follow.account)}</CatchStack></CatchGroundCard> : null}
      {!follow.phone && follow.error ? <CatchText as="p" role="alert" tone="danger" variant="body-small">{follow.error}</CatchText> : null}
      {share.open ? (
        <CatchGroundCard><CatchStack gap={12}>
          <CatchStack align="center" direction="row" gap={16}>
            <CatchQrCode label={copy.qrLabel(share.displayUrl)} size="m" value={share.url} />
            <CatchStack gap={8}>
              <CatchText as="p" tone="secondary" variant="body-small">{copy.shareCaption}</CatchText>
              <CatchText as="p" variant="title-row">{share.displayUrl}</CatchText>
              <CatchStack align="start">
                <CatchButton label={share.copyState === "copied" ? copy.copied : copy.copyLink} onPressed={share.copy} size="md" />
              </CatchStack>
              {share.copyState === "failed" ? <CatchText as="p" role="alert" tone="danger" variant="body-small">{copy.copyFailed}</CatchText> : null}
            </CatchStack>
          </CatchStack>
        </CatchStack></CatchGroundCard>
      ) : null}
    </CatchStack>
  );
}

type PhoneFollow = NonNullable<OrganizerPageController["follow"]["phone"]>;

/** Follow by phone (CAT-253): number and the WhatsApp tick, then code, then done. */
function OrganizerFollowSheet({error, name, phone}: {error: string; name: string; phone: PhoneFollow}) {
  const sheet = copy.followSheet;
  if (phone.step === "done") {
    return (
      <CatchGroundCard role="status"><CatchStack gap={6}>
        <CatchText as="p" variant="title-row">{sheet.doneTitle(name)}</CatchText>
        <CatchText as="p" tone="secondary" variant="body-small">{sheet.doneBody(phone.whatsapp)}</CatchText>
      </CatchStack></CatchGroundCard>
    );
  }
  return (
    <CatchGroundCard><CatchStack gap={12}>
      <CatchStack gap={4}>
        <CatchText as="p" variant="title-row">{phone.step === "phone" ? sheet.phoneTitle : sheet.codeTitle}</CatchText>
        <CatchText as="p" tone="secondary" variant="body-small">{phone.step === "phone" ? sheet.phoneBody(name) : sheet.codeBody(phone.shown)}</CatchText>
      </CatchStack>
      <CatchPhoneCodeStep
        {...phoneStepField}
        code={phone.code}
        copy={{...phoneCodeCopy, phone: sheet.phoneLabel, phoneHint: sheet.phonePlaceholder, send: sheet.sendCode,
          code: sheet.codeLabel, verify: sheet.confirm}}
        error={error}
        onChangeNumber={phone.changeNumber}
        onCodeChanged={phone.setCode}
        onPhoneChanged={phone.setNumber}
        onResend={phone.resendCode}
        onSend={phone.sendCode}
        onVerify={phone.confirm}
        pending={phone.pending}
        phone={phone.step === "code" ? phone.shown : phone.number}
        recaptchaId={phone.recaptchaId}
        resendIn={phone.resendIn}
        step={phone.step}
      >
        <CatchCheckboxInput label={sheet.whatsappTick}
          onChanged={phone.pending ? null : phone.setWhatsapp} value={phone.whatsapp} />
      </CatchPhoneCodeStep>
    </CatchStack></CatchGroundCard>
  );
}
