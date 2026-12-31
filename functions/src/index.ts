import {setGlobalOptions} from "firebase-functions";
import * as admin from "firebase-admin";

setGlobalOptions({
  region: "asia-south1",
  maxInstances: 50,
  memory: "512MiB",
});

admin.initializeApp();

// Each area lists the Functions it deploys in src/entries/<area>/functions.ts;
// functions/scripts/functionExports.cjs reads this list.
export * from "./entries/catchMessaging/functions";
export * from "./entries/payments/functions";
export * from "./entries/commercialTerms/functions";
export * from "./entries/organizerEventOfferRecipients/functions";
export * from "./entries/events/functions";
export * from "./entries/eventSuccess/functions";
export * from "./entries/eventRehearsal/functions";
export * from "./entries/places/functions";
export * from "./entries/organizers/functions";
export * from "./entries/publicPages/functions";
export * from "./entries/cityPlans/functions";
export * from "./entries/memberships/functions";
export * from "./entries/hostMemberships/functions";
export * from "./entries/customDomains/functions";
export * from "./entries/matching/functions";
export * from "./entries/marketplace/functions";
export * from "./entries/reviews/functions";
export * from "./entries/profiles/functions";
export * from "./entries/crossPaths/functions";
export * from "./entries/media/functions";
export * from "./entries/waitlist/functions";
export * from "./entries/safety/functions";
export * from "./entries/supportInbox/functions";
export * from "./entries/takedownRequests/functions";
export * from "./entries/discovery/functions";
export * from "./entries/moderation/functions";
export * from "./entries/demoOps/functions";
export * from "./entries/search/functions";
export * from "./entries/admin/functions";
export * from "./entries/entitlements/functions";
export * from "./entries/analytics/functions";
export * from "./entries/messaging/functions";
export * from "./entries/chats/functions";
export * from "./entries/programs/functions";
export * from "./entries/hostWork/functions";
export * from "./entries/moments/functions";
export * from "./entries/programRsvp/functions";
export * from "./entries/transport/functions";
export * from "./entries/doorJournal/functions";
export * from "./entries/organizerResponseQuery/functions";
export * from "./entries/organizerEventOffers/functions";
export * from "./entries/organizerFormAdmission/functions";
export * from "./entries/operations/functions";
export * from "./entries/instantDrafts/functions";
export * from "./entries/commands/functions";
export * from "./entries/salesDemo/functions";
export * from "./entries/salesAssistant/functions";
export * from "./entries/organizerInsights/functions";
export * from "./entries/partners/functions";
export * from "./entries/hostReadModels/functions";
export * from "./entries/chatSignals/functions";
export * from "./entries/guestEvents/functions";
export * from "./entries/acquisition/functions";
export * from "./entries/growth/functions";
export * from "./entries/money/functions";
export * from "./entries/hostAlerts/functions";
export * from "./entries/foundingHosts/functions";
export * from "./entries/cityInterest/functions";
export * from "./entries/walkthroughs/functions";
export * from "./entries/askOutmore/functions";
