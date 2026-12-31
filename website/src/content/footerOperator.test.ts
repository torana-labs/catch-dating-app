import {expect, it} from "vitest";
import {publishedLegalContent} from "./legal";
import {publicSiteCopy} from "./site";

it("the footer names the operator as the legal document does", () => {
  expect(publicSiteCopy.footerOperator).toBe(publishedLegalContent.ui.footerBody);
});
