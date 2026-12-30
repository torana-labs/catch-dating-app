import {copyRecord} from "./storedRecord";
import {contractFixture} from "./contractFixtures";

type Fields = Record<string, unknown>;

/**
 * An event as a public page lists it: the contract's own example, with the
 * event facts a test cares about in place of the example's.
 */
export function publicPageItem(event: Fields): Fields {
  const {item} = copyRecord(contractFixture<
    {item: Fields & {event: Fields}}>("event_public_page_doc"));
  return {...item, event: {...item.event, ...event}};
}
