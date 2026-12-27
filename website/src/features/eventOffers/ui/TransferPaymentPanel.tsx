import {CatchButton, CatchQrCode, CatchStack, CatchSurface, CatchText, useCatchPane} from "@catch/web-ui";
import {useState} from "react";
import {interpolateContent as fill} from "@content/interpolate";
import {transferPaymentCopy as copy} from "../../../content/transferPayment";
import type {OfferTransfer} from "../model/offerCheckoutModel";

/**
 * How to pay the organizer directly: a payment-app button on a phone, the QR
 * and the address to copy, the host's own words, and what happens next. It
 * says how to pay and never that anyone paid; the host confirms that.
 */
export function TransferPaymentPanel({amount, transfer}: {amount: string; transfer: OfferTransfer}) {
  const {split} = useCatchPane();
  const [copied, setCopied] = useState<"idle" | "copied" | "failed">("idle");
  const {payee, payeeName: name, qrText, reference, instructions} = transfer;
  // The organizer's own QR names no amount; one made for this offer does.
  const ownQr = qrText !== null && payee === null;
  const appLink = !split && qrText?.startsWith("upi://pay?") ? qrText : null;
  const copyPayee = async (value: string) => {
    try {
      await navigator.clipboard.writeText(value);
      setCopied("copied");
    } catch {
      setCopied("failed");
    }
  };
  return (
    <CatchSurface>
      <CatchStack gap={16}>
        <CatchStack gap={4}>
          <CatchText as="h2" variant="title-row">{fill(copy.title, {name})}</CatchText>
          <CatchText tone="secondary" variant="body-small">{fill(copy.amount, {amount})}</CatchText>
        </CatchStack>
        {appLink ? <CatchButton fill href={appLink} label={copy.openApp} /> : null}
        {qrText ? (
          <CatchStack align="start" gap={8}>
            <CatchQrCode label={fill(copy.qrLabel, {name})} size="l" value={qrText} />
            <CatchText tone="secondary" variant="body-small">
              {copy.scan}{ownQr ? ` ${fill(copy.enterAmount, {amount})}` : ""}
            </CatchText>
            {ownQr && !split ? <CatchText tone="secondary" variant="body-small">{copy.samePhone}</CatchText> : null}
          </CatchStack>
        ) : null}
        {payee ? (
          <CatchStack align="start" gap={4}>
            <CatchText tone="secondary" variant="body-small">{payee.label}</CatchText>
            <CatchText variant="body">{payee.value}</CatchText>
            <CatchButton label={copied === "copied" ? copy.copied : copy.copy} onPressed={() => void copyPayee(payee.value)}
              variant="secondary" />
            <CatchText role="status" tone="secondary" variant="body-small">{copied === "failed" ? copy.copyFailed : ""}</CatchText>
          </CatchStack>
        ) : null}
        {instructions ? (
          <CatchStack gap={4}>
            <CatchText tone="secondary" variant="body-small">{copy.instructions}</CatchText>
            <CatchText variant="body">{instructions}</CatchText>
          </CatchStack>
        ) : null}
        <CatchText variant="body">
          {reference ? fill(copy.next, {reference: reference.label}) : copy.nextNoReference}
          {reference ? ` ${reference.hint}` : ""}
        </CatchText>
      </CatchStack>
    </CatchSurface>
  );
}
