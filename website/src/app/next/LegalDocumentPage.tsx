import {publishedLegalContent} from "../../content/legal";
import type {PublicContact} from "../../content/publicContact";
import type {PublishedLegalPageKey} from "../../content/types";
import {LegalPage} from "../../features/legal/ui/LegalPage";

/** One published legal page by key, so only the legal pages load the legal text. */
export function LegalDocumentPage({page, contact}: {page: PublishedLegalPageKey; contact?: PublicContact}) {
  return <LegalPage page={publishedLegalContent.pages[page]} effectiveDate={publishedLegalContent.effectiveDate} contact={contact} />;
}
