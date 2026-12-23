/*
 * What the inbound message routers need from supply, which owns nominations:
 * reading links out of a message, who may nominate, and queueing requests.
 */

export interface ParsedNominations {
  nominations: Array<{urls: string[]; notes: string | null}>;
  unreadable: string[];
  droppedNominations: number;
}

/** A registered nominator, credited with what they send. */
export interface MessageNominator {
  nominatorId: string;
  role: "associate" | "partner";
  uid: string;
  partnerId: string | null;
  defaultMarket: string | null;
}

export interface NominationSteps {
  parse: (text: string) => Promise<ParsedNominations>;
  /** The nominator registered for this sender on the channel, if any. */
  resolveNominator: (sender: string, now: Date) =>
    Promise<MessageNominator | null>;
  queue: (message: {
    messageKey: string;
    receivedAtMillis: number;
    nominator: MessageNominator;
    parsed: ParsedNominations;
  }) => Promise<{outcome: "queued" | "rate_limited"; requests: unknown[]}>;
}

/** What publishing a finished nomination decided. */
export type NominatedListingOutcome =
  | {outcome: "published"; canonicalPath: string}
  | {outcome: "needs_review"};
