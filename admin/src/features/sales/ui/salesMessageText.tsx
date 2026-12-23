import {CatchStack, CatchText} from "@catch/web-ui";

/** A message exactly as it goes out: every line on its own line, blank ones included. */
export function salesMessageText(text: string) {
  return <CatchStack gap={0}>
    {text.split("\n").map((line, index) => <CatchText as="p" key={`${index}:${line}`} variant="body">{line || "\u00a0"}</CatchText>)}
  </CatchStack>;
}

/** The address alone, for a table's column: "@example.club" or "hello@example.test". */
export const salesRecipientText = (channel: "instagram_dm" | "email", recipient: string | null | undefined) =>
  !recipient ? "None on record" : channel === "email" ? recipient : `@${recipient.replace(/^@/u, "")}`;

/** "@example.club on Instagram", "hello@example.test by email". */
export function salesRecipientLabel(channel: "instagram_dm" | "email", recipient: string | null | undefined): string {
  if (!recipient) return channel === "email" ? "Email, no address on record" : "Instagram, no handle on record";
  return `${salesRecipientText(channel, recipient)} ${channel === "email" ? "by email" : "on Instagram"}`;
}
