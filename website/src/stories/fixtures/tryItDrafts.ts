import type {TryItDraftsClient} from "../../features/tryIt/model/tryItDrafts";
import type {TryItDrafts, TryItDraftsLinkStatus} from "../../shared/firebase/firebase";
import {fixtureEventId, fixtureOrganizerId} from "./tryItCommands";

/** A phone number's drafts as getTryItDrafts answers them: fictional, with the WhatsApp messages still off. */
export const fixtureDrafts: TryItDrafts = {
  organizer: {organizerId: fixtureOrganizerId, name: "Driftwood Bay Runners", marketId: "in-mh-mumbai", publishStatus: "draft"},
  deletesAt: "2027-01-30T08:00:00.000Z",
  events: [
    {eventId: fixtureEventId, name: "Salt Air Social Run", localDate: "2099-11-22", localStartTime: "06:30", guestCount: 32},
    {eventId: "evtLastSupper0000001", name: "Sunday Supper", localDate: "2026-11-08", localStartTime: "19:00", guestCount: 1},
  ],
  forms: [{formId: "frmRunnerSignUp00001", title: "Runner sign-up"}],
  whatsapp: {link: false, reminder: false},
};

/** A drafts client that answers from here and counts the links asked for. */
export function scriptedDraftsClient(drafts: TryItDrafts | Error = fixtureDrafts, link: TryItDraftsLinkStatus | Error = "sent"):
  TryItDraftsClient & {readonly asked: () => number} {
  let asked = 0;
  return {
    asked: () => asked,
    async read() {
      if (drafts instanceof Error) throw drafts;
      return drafts;
    },
    async sendLink() {
      asked += 1;
      if (link instanceof Error) throw link;
      return link;
    },
  };
}
