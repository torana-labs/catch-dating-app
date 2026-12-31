import {CatchSiteDock} from "@catch/web-ui";
import {useHostQuestionHref} from "../../../shared/site";
import {usePlaybookPhoneBarController} from "../controllers/usePlaybookPhoneBarController";

/**
 * The phone bar of the pages whose content turns it on (`footer.phoneBar`):
 * Start free, or the page's own header action, and WhatsApp with the page's
 * topic typed.
 */
export function PlaybookPhoneBar({pageId, action}: {pageId: string; action?: {readonly label: string; readonly href: string}}) {
  const bar = usePlaybookPhoneBarController(pageId, action);
  const whatsapp = useHostQuestionHref();
  return (
    <CatchSiteDock
      concealed={bar.concealed}
      label={bar.label}
      primary={bar.start}
      whatsapp={{label: bar.whatsappLabel, href: whatsapp, onClick: () => bar.trackWhatsapp(whatsapp)}}
    />
  );
}
