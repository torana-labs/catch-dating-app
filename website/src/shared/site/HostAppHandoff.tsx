import {CatchButton, CatchGroundCard, CatchStack, CatchText} from "@catch/web-ui";
import {hostAppHandoffCopy as copy, hostAppStoreLinks} from "../../content/hostAppHandoff";

/**
 * The end of a web flow that continues in the Host app: the two store
 * buttons, and the web Forms editor when the page has one to offer.
 * Signing in with the same contact is what carries the host's work across.
 */
export function HostAppHandoff({webHref}: {webHref?: string | null}) {
  const stores: Array<{href: string; label: string}> = ([
    hostAppStoreLinks.ios ? {href: hostAppStoreLinks.ios, label: copy.appStore} : null,
    hostAppStoreLinks.android ? {href: hostAppStoreLinks.android, label: copy.googlePlay} : null,
  ] as const).flatMap((link) => link ? [{href: link.href, label: link.label as string}] : []);
  return <CatchGroundCard ground="white" outlined>
    <CatchStack gap={12}>
      <CatchText as="h2" variant="title-row">{copy.title}</CatchText>
      <CatchText as="p" variant="body">{copy.body}</CatchText>
      <CatchStack align="start" direction="row" gap={8} wrap>
        {stores.map((link) => <CatchButton href={link.href} key={link.label} label={link.label} size="md" />)}
        {webHref ? <CatchButton href={webHref} label={copy.openOnWeb} size="md" variant="quiet" /> : null}
      </CatchStack>
    </CatchStack>
  </CatchGroundCard>;
}
