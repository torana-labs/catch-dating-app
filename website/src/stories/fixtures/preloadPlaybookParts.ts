import {beforeAll} from "vitest";
import {preloadPlaybookTools} from "../../features/playbook/model/playbookLeadForms";
import {preloadPlaybookSections} from "../../features/playbook/ui/PlaybookSections";

/*
 * A playbook page's try-it tools and custom sections load once the page has
 * drawn (shared/lazyPart). Import this file in a test that draws a page and
 * reads a tool at once; shared/lazyPart.test.tsx covers the wait.
 */
beforeAll(async () => {await Promise.all([preloadPlaybookTools(), preloadPlaybookSections()]);});
