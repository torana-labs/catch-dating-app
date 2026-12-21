import {CatchButton, CatchGroundCard, CatchStack, CatchText} from "@catch/web-ui";

interface HandoffLink {href: string; label: string}

/**
 * The end of a web flow that continues in the Host app: a heading, one line,
 * the store buttons, and a quiet web link when the page has one. Signing in
 * with the same contact is what carries the host's work across. Callers
 * pass the words and links from their own content.
 */
export function HostAppHandoff({title, body, stores, web}: {
  title: string; body: string; stores: HandoffLink[]; web: HandoffLink | null;
}) {
  return <CatchGroundCard ground="white" outlined>
    <CatchStack gap={12}>
      <CatchText as="h2" variant="title-row">{title}</CatchText>
      <CatchText as="p" variant="body">{body}</CatchText>
      <CatchStack align="start" direction="row" gap={8} wrap>
        {stores.map((link) => <CatchButton href={link.href} key={link.label} label={link.label} size="md" />)}
        {web ? <CatchButton href={web.href} label={web.label} size="md" variant="quiet" /> : null}
      </CatchStack>
    </CatchStack>
  </CatchGroundCard>;
}
