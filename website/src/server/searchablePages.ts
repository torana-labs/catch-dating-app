import {pageMeta} from "../app/pageMeta";

/** The site's own pages that search engines may list: those whose metadata sets no robots rule. */
export const searchablePagePaths: readonly string[] = Object.values(pageMeta)
  .filter((meta) => !meta.robots).map((meta) => meta.canonicalPath);
