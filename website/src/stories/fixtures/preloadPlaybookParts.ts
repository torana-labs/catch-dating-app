import {beforeAll} from "vitest";
import {playbookToolParts} from "../../features/playbook/model/playbookLeadForms";
import {CustomPart} from "../../features/playbook/ui/PlaybookSections";

/*
 * A playbook page's try-it tools and custom sections are next/dynamic parts,
 * which Next draws on the server; under Vitest they load once drawn. Import
 * this file in a test that draws a page and reads a tool at once.
 */
type Preloadable = {render: {preload(): Promise<unknown>}};
beforeAll(async () => {
  await Promise.all([...playbookToolParts, CustomPart].map((part) => (part as unknown as Preloadable).render.preload()));
});
