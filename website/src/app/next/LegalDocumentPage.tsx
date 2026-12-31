import {publishedLegalContent} from "../../content/legal";
import type {PublishedLegalPageKey} from "../../content/types";
import {LegalPage} from "../../features/legal/ui/LegalPage";

/** One published legal page by key, so only the legal pages load the legal text. */
export function LegalDocumentPage({page}: {page: PublishedLegalPageKey}) {
  return <LegalPage page={publishedLegalContent.pages[page]} effectiveDate={publishedLegalContent.effectiveDate} />;
}
