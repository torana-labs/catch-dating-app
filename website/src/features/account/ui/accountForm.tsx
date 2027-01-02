import {CatchDateField, CatchField, CatchPhoneCodeStep, CatchText} from "@catch/web-ui";
import {TermsLine} from "./TermsLine";
import {optionalAccountFields} from "../../../shared/contracts/generated/profileRequirements";
import {accountCopy} from "../../../content/account";
import type {WebsiteAccountController} from "../controllers/useWebsiteAccountController";
import {SignInButton} from "./SignInSheet";
import {phoneCodeCopy, phoneStepField} from "@content/phoneField";

/**
 * Inline account step shared by follow, event and claim actions: the phone
 * code inline, and the sign-in sheet's Google and email link one tap away. A claim has
 * no age rule, so it leaves the optional birth date out, and names the send
 * action as its board does.
 */
export function renderAccountForm(account: WebsiteAccountController, {askBirthDate = true, sendCodeLabel = accountCopy.sendCode}: {askBirthDate?: boolean; sendCodeLabel?: string} = {}) {
  if (account.loading) return <CatchText as="p" tone="secondary" role="status" variant="body-meta">{accountCopy.loading}</CatchText>;
  if (account.ageIneligible) return <CatchText as="p" role="status" variant="body-small">{accountCopy.ageIneligible}</CatchText>;
  const editable = account.pending ? "inactive" : "editable";
  return <CatchPhoneCodeStep
    {...phoneStepField}
    code={account.code}
    copy={{...phoneCodeCopy, phone: accountCopy.phone, send: account.verified ? accountCopy.continue : sendCodeLabel,
      code: accountCopy.code, verify: accountCopy.verify}}
    error={account.status.tone === "is-error" ? account.status.message : null}
    footer={<TermsLine />}
    id={account.id}
    leading={<CatchField
      recipe="input"
      id={`${account.id}-name`}
      autoComplete="name"
      title={accountCopy.name}
      maxLength={80}
      value={account.displayName}
      onChanged={(value) => account.setDisplayName(value)}
      inputMode={editable}
    />}
    message={account.status.message}
    onChangeNumber={account.restartVerification}
    onCodeChanged={account.setCode}
    onPhoneChanged={account.setPhoneNumber}
    onResend={() => void account.resendCode()}
    onSend={(event) => void account.handleSubmit(event)}
    onVerify={(event) => void account.handleSubmit(event)}
    otherWays={account.uid ? null : <SignInButton label={accountCopy.otherWays} />}
    pending={account.pending}
    phone={account.phoneNumber}
    phoneVerified={account.verified}
    recaptchaId={account.recaptchaId}
    resendIn={account.resendIn}
    step={account.stage === "code" ? "code" : "phone"}
  >
    {!account.account?.dateOfBirth && (account.ageRequired ||
      (askBirthDate && optionalAccountFields.includes("dateOfBirth"))) ? <CatchDateField
      autoComplete="bday"
      id={`${account.id}-birth`}
      label={account.ageRequired ? accountCopy.requiredBirth : accountCopy.optionalBirth}
      onChanged={account.pending ? null : account.setDateOfBirth}
      optional={!account.ageRequired}
      value={account.dateOfBirth}
    /> : null}
  </CatchPhoneCodeStep>;
}
