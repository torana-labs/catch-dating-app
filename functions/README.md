# Cloud Functions

Functions are deployed to `asia-south1` in all Firebase environments:

- `dev` -> `catchdates-dev`
- `prod` -> `catch-dating-app-64e51`

Global concurrency ceiling is 50 (`maxInstances` in `src/index.ts`).
Per-function overrides can be added to individual `onCall` / `onDocumentCreated`
options when specific functions need higher or lower limits.

## Catch-owned WhatsApp webhook

`catchWhatsappWebhook` receives Meta's verification challenge and signed
`messages` callbacks for one configured Catch-owned WABA and phone number.
It remains disabled by default and does not activate organizer messaging or
send any message. Signed incoming messages and individual delivery statuses
are persisted idempotently in the server-only `catchWhatsappWebhookEvents`
collection with 30-day TTL. Receipt order does not overwrite delivery state.
Message text is limited to 4,096 characters with an explicit truncation flag;
media is recorded by message type without downloading it. Application logs
omit callback bodies, participant identifiers, verify tokens and app secrets.

Before live setup, provision the exact Catch app's `CATCH_WHATSAPP_APP_SECRET`
and an independently generated, at least 32-character
`CATCH_WHATSAPP_WEBHOOK_VERIFY_TOKEN` in that environment's Secret Manager.
Set `CATCH_WHATSAPP_WABA_ID` and `CATCH_WHATSAPP_PHONE_NUMBER_ID` only for the
reviewed sender. Those ids plus both secrets activate the receiver; any missing
value keeps it inert with a 503 before persistence.
No access token is required by this receiving endpoint. Secrets, public endpoint
deployment and Meta subscriptions require separate operator approval. The
metadata-only deployment readiness gate requires both enabled secrets and an
active `catchWhatsappWebhookEvents.expiresAt` TTL policy for this exact target;
provision those prerequisites before its first deployment.

After deployment, read back the actual HTTPS URL rather than assuming it exists.
Use that URL and the verify token in Meta's Catch app production setup; subscribe
to `messages` and subscribe the same app to the exact WABA. Verify a challenge,
wrong-token/signature rejection, and an approved signed test receipt. Publishing,
real-number registration, outbound credentials/templates/billing, sending,
Catch Inbox processing, consent/suppression and operational workflow activation
remain separate setup steps. A stored callback does not authorize a reply or
an event-operation action. Check the exact live TTL policy before receiving
real messages; a source `expiresAt` field alone is not proof of retention.

Protocol: [Meta webhook overview](https://developers.facebook.com/documentation/business-messaging/whatsapp/webhooks/overview/)
and [endpoint setup](https://developers.facebook.com/documentation/business-messaging/whatsapp/webhooks/create-webhook-endpoint).

## Catch-owned WhatsApp receipt consumers

`onCatchWhatsappWebhookEventCreated` processes exact sender-scoped receipts. A
delivery status finds its Support message by the saved WhatsApp message ID; the
sender applies any status that arrived before it saved that ID. Replay does not
send a message, overwrite raw receipts or extend their TTL.

`CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED` defaults to false independently of
the receiving endpoint. The deployment parameter materializer explicitly emits
false and rejects true or malformed overrides in this offline milestone.
These consumers have no provider credentials or sending authority. Signed STOP
receipts and sender/endpoint suppression commit atomically at ingress even when
consumers are disabled; retained STOP processing only repairs suppression and
cannot establish completeness of history lost to TTL.

## Function inventory

These rows name the current exported Functions, including exports that remain
dormant pending activation. Historical Function names belong in prose outside
the inventory. `node tool/audit/check_fn_readme_inventory.mjs --write` keeps the
rows between the markers in step with the export list: it drops removed exports
and lists new ones under "Not yet described" for you to move and describe.

Each area lists the Functions it deploys in `src/entries/<area>/functions.ts`,
as named re-exports from modules anywhere under `src/domain`, `src/surfaces`,
`src/platform` or the area's own `wiring/` and `dispatch/` folders. The area
decides the codebase, so moving a module never moves its Function.
`src/index.ts` holds the setup (global options, Admin SDK initialization) and
one `export * from "./entries/<area>/functions";` per area. To add a Function, add its
re-export to its area's `functions.ts`; a new area also needs its star line in
`src/index.ts` and a codebase in `deploy-codebases.json`.
`scripts/functionExports.cjs` is the one reader of this list: it accepts only
that shape and fails on a name two areas both export.

<!-- fn-inventory:start (generated rows: node tool/audit/check_fn_readme_inventory.mjs --write) -->
| Function | File | Purpose |
|----------|------|---------|
| `onHostContactTraitsSummaryChanged` / `onHostContactChannelSummaryChanged` / `onHostContactVocabularySummaryChanged` / `onHostAudienceSummaryCoverageChanged` / `onHostGroupSummaryChanged` / `onHostApplicationEvidenceSummaryChanged` / `onHostResponseConversionSummaryChanged` / `onHostResponseSourceLabelSummaryChanged` / `onHostResponseContactOriginChanged` | `src/surfaces/host/hostReadModels/triggers.ts` | Current-source, organizer-scoped People/Forms/private Events/Groups/Responses read-model reconciliation; views are SDK-readable metadata, never mutation or permission authority. |
| `onHostResponseSummaryOfferChanged` | `src/surfaces/host/hostReadModels/responseOfferTriggers.ts` | An `organizerEventOffers` write recomputes the derived `offer` (and `reviewStatus` copy) on the response summaries of the application it came from, before and after. |
| `onOrganizerAttentionParticipationChanged` / `onOrganizerAttentionAssistanceCaseChanged` / `onOrganizerAttentionProviderSyncChanged` / `onOrganizerAttentionAutomationRuleChanged` / `onOrganizerAttentionAutomationRunChanged` / `onOrganizerAttentionMomentSendChanged` / `onOrganizerAttentionEventOfferChanged` / `onOrganizerAttentionPaymentAccountChanged` / `sweepOrganizerAttention` | `src/surfaces/host/hostReadModels/attentionTriggers.ts` | Write the Host Today attention queue (`organizerAttentionItems`) and its schedule (`organizerAttentionSchedules`) ahead of time: one current-source transaction per affected organizer on each source write, plus a five-minute sweep for items that become due or expire with no write. Over-cap sources and invalid source rows record only the schedule. |
| `onHostEventSetupViewPreferencesChanged` / `onHostEventSetupViewAttendeeImportChanged` / `onHostEventSetupViewParticipationChanged` / `onHostEventSetupViewWaitlistOfferChanged` / `onHostEventSetupViewEventOfferChanged` / `onHostEventSetupViewMomentChanged` | `src/surfaces/host/hostReadModels/eventSetupViewTriggers.ts` | Write each event's manager setup view (`hostEventSetupViews`) ahead of time from the event, its preferences, its organizer, the commitment collections and its start reminder moment (the facts: tickets sold, takings, arrival message); publication readiness leaves time to the phone, so there is no sweep. Invalid sources are recorded on the view. |
| `onHostEventSetupDefaultViewDefaultsChanged` | `src/surfaces/host/hostReadModels/eventSetupDefaultViewTriggers.ts` | Write each organizer's setup defaults view (`hostEventSetupDefaultViews`), hashes included, from the organizer and its defaults document. |
| `onHostEventCaseViewCaseChanged` | `src/surfaces/host/hostReadModels/eventCaseViewTriggers.ts` | Write one `hostEventCaseViews` row per live practical guest-help request ahead of time; restricted safety requests never get a view and replaced guest sources are redacted. |
| `onHostEventDeliveryViewMessageChanged` / `onHostEventDeliveryViewGuestChanged` / `onHostEventDeliveryViewRunChanged` | `src/surfaces/host/hostReadModels/eventDeliveryViewTriggers.ts` | Write one `hostEventDeliveryViews` row per live message ahead of time, with the instant its manual handoff lapses for the phone's clock. |
| `adminSendCatchWhatsappReply` | `src/domain/messaging/catchMessaging/whatsappReplyHandlers.ts` | Sends a staff reply to a Support conversation, or the follow-up template to a host lead, from our own WhatsApp number; checks STOP and WhatsApp's 24-hour window and sends once per request. |
| `catchWhatsappWebhook` | `src/domain/messaging/catchMessaging/whatsappWebhook.ts` | Separate Catch-owned signed message/status ingress, disabled by default; private immutable receipts and no outgoing messages. |
| `onCatchWhatsappWebhookEventCreated` | `src/domain/messaging/catchMessaging/whatsappReceiptConsumer.ts` | Disabled Catch receipt projection and idempotent STOP repair; scoped to the configured sender. With `SUPPLY_MESSAGE_NOMINATIONS_ENABLED`, routes each inbound non-STOP text through `inboundRouter.ts` (nomination, 1-or-2 question, or support) and sends at most one automatic reply per message and purpose, never to a STOPped number. |
| `onMessageNominationListingReady` | `src/domain/messaging/catchMessaging/listingReadyReply.ts` | When a message-nominated Supply Intake request completes, publishes it first when a registered associate sent a complete listing (`supplyIntake/autoPublish.ts`), then tells a WhatsApp nominator in the same thread, once per organizer, inside the 24-hour window. Instagram nominators get no later message. Off unless `SUPPLY_MESSAGE_NOMINATIONS_ENABLED` and the receipt consumers are on. |

### Sales and related workflow registrations (September 2026)

These are generic software capabilities. Strategy policies, prospect records and source exports remain private configuration.

| Function | File | Purpose |
|----------|------|---------|
| `adminListSalesAccounts` / `adminGetSalesAccount` / `adminListSalesTasks` / `adminListSalesOpportunities` / `adminListSalesCustomFields` / `adminGetSalesReceipt` / `adminListSalesInboundIntents` / `adminListSalesImports` / `adminListSalesImportHosts` / `adminPreviewSalesImport` / `adminPreviewSalesImportCompensation` / `adminApplySalesImportCompensation` / `adminListSalesContacts` / `adminListSalesEvidence` / `adminCreateSalesAccount` / `adminUpdateSalesAccount` / `adminUpsertSalesTask` / `adminUpsertSalesOpportunity` / `adminRecordSalesActivity` / `adminCreateSalesCustomField` / `adminSetSalesCustomFieldValue` / `adminLinkSalesInboundIntent` / `adminApplySalesImport` / `adminUpsertSalesContact` / `adminAddSalesEvidence` / `adminSetSalesAccountSuppression` / `adminSettleSalesDuplicate` / `adminSetSalesContactability` / `adminProposeSalesEvidence` / `adminReviewSalesEvidenceProposal` / `adminListSalesEvidenceProposals` / `adminGetSalesCommercialDetail` / `adminListSalesCommercialReport` / `adminUpsertSalesPilotPlan` / `adminReviseSalesQuote` / `adminApproveSalesQuote` / `adminAcceptSalesQuote` / `adminAttestSalesHostSettlement` | `src/domain/sales/callables.ts` | Private employee Sales records, reviewed imports/corrections, pilot/quote review and Owner settlement attestation; a logged reply closes the outreach follow-ups before it and moves the deal into conversation; an import keeps each row's emails and phones, which the People tab offers as contacts with the import row as their evidence; no outreach sending or provider confirmation. |
| `adminSaveSalesQualificationPolicy` | Callable | Admin, `catch-admin` CLI | `salesSettings/qualificationPolicy` | Admin Owner saves the private qualification policy (`src/domain/sales/qualificationPolicy.ts`): rules, holds, a revision, and the hash the server computes. Changed rules need a new version. |
| `adminNextSalesOutreach` / `adminConfirmSalesOutreach` / `adminGetSalesOutreachStatus` / `adminSaveSalesOutreachPolicy` / `adminSaveSalesOutreachTemplates` | Callable | Admin, `catch-admin` CLI | `salesOutreachQueue`, `salesActivities`, `salesTasks`, `salesOpportunities`, `salesOpportunityStageHistory`, `salesSettings/outreachPolicy`, `salesSettings/outreachTemplates` | The outreach queue (`src/domain/sales/outreach.ts`). Next leases approved drafts to the caller under the private daily new-conversation cap, rechecking account, contact, privacy and do-not-list state; confirm records a send (actor-attested, never provider-confirmed), opens the follow-up and moves a new opportunity to contacted. Outmore sends nothing itself. |
| `adminSaveSalesIntelligencePolicy` / `adminSaveSalesFactorAssessment` / `adminSaveSalesIntelligenceClause` / `adminReviewSalesIntelligenceClause` / `adminSaveSalesScoreSnapshot` / `adminReviewSalesOutreachDraft` / `adminCopySalesOutreachDraft` / `adminGetSalesIntelligenceScore` / `adminGetSalesIntelligenceCatalog` / `adminListSalesOutreachDrafts` / `adminBuildSalesOutreachInput` / `adminGenerateSalesOutreachDraft` / `adminGetSalesOutreachDraftJob` / `adminGetSalesOutreachDraft` | `src/domain/sales/salesIntelligence/callables.ts` | Private evidence-backed fit assessments, approved wording and reviewed draft jobs; policy remains Owner-controlled. |
| `adminListSalesOutreachProposals` / `adminReviewSalesOutreachProposal` | `src/surfaces/admin/salesOutreachProposals.ts` | One Owner decision on a new host's evidence, person, handle and first message. |
| `registerSalesPartner` / `nominateSalesOrganizer` / `getSalesPartnerWorkspace` / `decideSalesPartnerAssignment` / `updateSalesPartnerAssignment` / `adminAssignSalesPartner` / `adminRevokeSalesPartnerAccess` / `adminGetSalesPartnerAccess` | `src/domain/sales/partners/callables.ts` | Terms-bound partner membership, self-reported organizer nominations, assignment-scoped workspace and explicit partner or employee assignment decisions, and an admin read of one host's reservation and that partner's membership for revoke and re-offer; no organizer identity claim or outreach authority. |
| `generateSalesPartnerOutreach` / `getSalesPartnerOutreachJob` / `getSalesPartnerOutreachDraft` / `reviewSalesPartnerOutreachDraft` / `copySalesPartnerOutreachDraft` / `recordSalesPartnerManualSend` / `getSalesPartnerPreparation` | `src/domain/sales/partners/callables.ts` | Current-assignment, evidence-backed preparation and editable outreach drafts with partner factual/tone review, manual copy and human-send attestation; never sends or provider-confirms a message. |
| `getSalesDemoSetup` / `prepareSalesDemoFormDraft` / `getSalesDemoPreview` / `startSalesDemo` / `getSalesDemoSession` / `advanceSalesDemo` / `adminSaveSalesDemoBlueprint` / `adminReviewSalesDemoBlueprint` / `adminWithdrawSalesDemoBlueprint` / `adminIssueSalesDemoInvitation` / `adminRevokeSalesDemoInvitation` / `adminGetSalesDemoBlueprint` / `adminGetSalesDemoInvitation` / `adminGetSalesDemoCapability` / `adminListSalesDemoBlueprints` / `adminListSalesDemoInvitations` / `expireSalesDemos` | `src/domain/sales/salesDemo/callables.ts` | Reviewed private synthetic demos, contact-bound invitations, sessions, expiry and verified-manager handoff to a private Forms draft; no automatic publication or claim approval. |
| `createSalesDemoContinuation` / `getSalesDemoContinuation` / `prepareSalesDemoContinuationForm` | `src/domain/sales/salesDemo/callables.ts` | Auth-bound preservation and resumption of one completed private synthetic demo setup, with current invitation, capability, Sales and Forms authority checks before a private draft handoff; no publication authority. |
| `adminGetSalesDemoPartnerReview` / `adminShareSalesDemoPartnerReview` | `src/domain/sales/salesDemo/callables.ts` | Owner review and time-bounded sharing or withdrawal of one exact synthetic preview for the currently assigned partner; invitations, capabilities and organizer control remain unchanged. |
| `openLink` | `src/surfaces/website/publicPages/openLink.ts` | Public site link (`/go/<token>`): an uncached redirect to one of our own pages, or to `/link-unavailable/`. Records the open for a personal link, or adds to a total for an anonymous one. Sets no cookie and stores no IP address. |
| `openOutreachLink` | `src/domain/sales/salesDemo/outreachLinkHttp.ts` | No longer in use: Hosting sends `/go/` to `openLink`. It stays until that rule is live in production, then goes. |
| `adminPreviewSalesPartnerMarketing` / `adminApproveSalesPartnerMarketing` / `adminRevokeSalesPartnerMarketing` / `getSalesPartnerMarketingAssets` | `src/domain/sales/partners/callables.ts` | Staff let one partner use exact approved wording about one organizer, for one campaign and channel until a date, or end it early; the partner reads that wording while it lasts. Sends and publishes nothing. |
| `getSalesPartnerDemoReviews` / `proposeSalesPartnerDemoWording` | `src/domain/sales/partners/callables.ts` | Assignment-scoped reading of explicitly shared synthetic previews and partner wording proposals pending Owner review; no demo mutation, capability approval, organizer control or sending. |
| `salesAssistant` | `src/entries/salesAssistant/wiring/http.ts` | The Admin agent door: MCP at the Admin site's `/mcp` with its OAuth server, for Sales and the rest of Admin ([owner doc](src/surfaces/admin/agentDoor/README.md)), and Sales' scoped HTTPS actions for registered assistants |
| `adminGetAssistantConnection` / `adminDecideAssistantConnection` | `src/surfaces/admin/salesAssistant/connectionCallables.ts` | A staff member reads a pending MCP connection and answers it for an assistant that acts for them; anyone but the Owner asks the Owner first |
| `adminListAssistantConnections` / `adminUpdateAssistantConnection` | `src/surfaces/admin/salesAssistant/connectionCallables.ts` | The assistants a staff member connected, or every one for the Owner: what each may do, and renewing, changing or ending it |
| `adminListAssistantRequests` / `adminDecideAssistantRequest` | `src/entries/admin/wiring/assistantRequests.ts` | What waits for the caller: actions their assistants ask for and, for the Owner, staff connecting an assistant. Approving runs the action as the caller |
| `adminListAssistantActivity` | `src/surfaces/admin/agentDoor/requestCallables.ts` | What one assistant did in the last 30 days, without contents, for its person or the Owner |
| `adminListSalesFitQueue` / `adminRefreshSalesFitQueue` / `adminRefreshSalesFitQueueBatch` | `src/domain/sales/salesFitQueue/callables.ts` | Current evidence-qualified fit projections and bounded company-wide refresh/list operations. |
| `adminPreviewSalesImportHistory` / `adminApplySalesImportHistory` / `adminListSalesImportHistory` / `adminListSalesImportHistoryRows` | `src/domain/sales/callables.ts` | Owner-reviewed historical source promotion and employee history reads; imported notes do not establish contact permission or delivery. |
| `adminGetSalesFunnelReport` | `src/domain/sales/salesReporting/callables.ts` | Employee-only bounded snapshot of company hosts, opportunities, stage entries, follow-up obligations, lifecycle counts and reply rates by channel, recipient type and copy feature; refuses partial totals. |
| `adminReviewSalesPrivacyPolicy` / `adminRestrictSalesOrganizer` / `adminPreviewSalesPrivacyPlan` / `adminReviewSalesPrivacyPlan` / `adminApplySalesPrivacyBatch` / `adminGetSalesPrivacyCase` | `src/domain/sales/salesPrivacy/callables.ts` | Owner policy review, permanent restriction, exact cleanup inventory/review and bounded deletion batches; retained and external records remain explicit. |


### Callable (client-invoked)

| Function | File | Purpose |
|----------|------|---------|
| `setOrganizerTrackingSettings` | `src/domain/insights/analytics/organizerTrackingSettings.ts` | Manager-scoped, revision-fenced Meta Pixel and GA4 configuration. The public, disabled/null-ID projection lives on the page read models (`src/surfaces/website/publicPages`). |
| `createRazorpayHostPaymentAccount` / `refreshRazorpayHostPaymentAccount` | `src/domain/payments/razorpayHostAccounts.ts` | Create or continue a Razorpay Route linked account and refresh its activation state |
| `createStripeHostOnboardingLink` / `refreshStripeHostPaymentAccount` | `src/domain/payments/stripeHostAccounts.ts` | Create Stripe Connect hosted onboarding and refresh its account state |
| `createStripeCheckoutSession` | `src/domain/bookings/createStripeCheckoutSession.ts` | Create a non-INR Stripe destination checkout for an enabled host account. Paid host-membership members-only and early-access gates apply; the charge stays at list price because member prices apply only in the membership's currency |
| `previewOrganizerFormAdmission` / `commitOrganizerFormAdmission` | `src/domain/forms/organizerFormAdmission/callable.ts` | Read-only preview and atomic manager-reviewed free/manual-payment admission; validates current response, CRM origin or native application approval, issued offer, and ready seat ledger before roster and receipt writes |
| `previewEventOffers` / `commitEventOffers` / `mutateEventOffer` / `prepareEventOfferHandoff` / `configureEventOfferPreferences` / `previewEventOfferPreferences` | `src/domain/forms/organizerEventOffers/` | Reviewed event-specific offers and manual bank-reference review; private storage, historical payment snapshots, no admission/provider effects |
| `tellEventGuestsPhotosReady` | `src/domain/messaging/eventRunUpdates/photosReady.ts` | Tell every guest who came that the event's photos are ready, each once. Off by default. |
| `onEventContestsRunUpdate` / `onEventGroupRunUpdate` / `onEventPlanRunUpdate` | `src/domain/messaging/eventRunUpdates/triggers.ts` | Tell each guest once about their team, next match or stage turn, and results, in the app or by email. Off by default. |
| `sendEventOfferPaymentRequest` | `src/domain/messaging/paymentRequests/` | Ask one guest to pay for an open offer by the organizer's payment link or written instructions, by email or the platform's WhatsApp, once per offer generation and lane |
| `createPrivateEventSetup` / `createPrivateEventSeries` / `updatePrivateEventBasics` / `updatePrivateEventPreferences` / `updatePrivateEventDetails` | `src/domain/events/progressiveSetup/` | Manager-only basic event setup, private event-local payment/preferences snapshots and sanitized reopen; mutations remain closed pending privacy migration |
| `queryOrganizerFormResponses` | `src/domain/forms/organizerResponseQuery/` | Manager-only bounded typed filtering/sorting, safe display page and structured stale-result errors |
| `updateOrganizerEventSetupDefaults` | `src/domain/formats/eventSetupDefaults/callables.ts` | Revision-fenced save of event setup defaults; managers read them through `hostEventSetupDefaultViews`; no provider activation |
| `createEvent` / `updateEvent` / `cancelEvent` / `deleteEvent` | `src/entries/events/wiring/` | Host-owned event mutation surface; creates published events at `setupRevision` 1 and edits, cancels or deletes published events only |
| `upsertOrganizerEventVenue` | `src/domain/events/organizerEventVenues.ts` | Create, update, archive, or restore one organizer-owned reusable event venue |
| `publishEventLivePosition` | `src/domain/events/eventLivePositions.ts` | Publish or clear a short-lived foreground Host/operator position when the event route policy and exact operator grant allow it |
| `signUpForFreeEvent` | `src/entries/events/wiring/` | Book a free event |
| `cancelEventSignUp` | `src/domain/bookings/` | Cancel booking (refunds paid events) |
| `configureEventRegistration` / `managePublicEventCheckout` | `src/domain/bookings/publicRegistration/callables.ts` | Explicit manager registration settings and phone-authorized public paid checkout, the only INR paid-seat sale path (organizer's own Razorpay via `razorpayOAuth`; Catch's account only when routing explicitly selects `razorpayRoute`); frozen terms, seat holds, admission, cancellation and recovery |
| `setEventPublication` | `src/domain/events/progressiveSetup/callables.ts` | Manager-only revision-fenced publish/unpublish |
| `publishEventSeries` | `src/domain/events/progressiveSetup/seriesPublication.ts` | Publishes up to 8 dates of a weekly series, each filled from its published event and with its own outcome |
| `joinEventWaitlist` / `leaveEventWaitlist` | `src/domain/bookings/` | Join or leave a full event's waitlist |
| `placeDetails` / `placesAutocomplete` | `src/domain/discovery/places/` | Google Places lookup seam for event locations |
| `createOrganizer` | `src/domain/organizers/` | Create a canonical organizer and follow it as owner |
| `updateOrganizer` | `src/domain/organizers/` | Organizer-owned canonical mutation surface |
| `addOrganizerManager` / `removeOrganizerManager` / `transferOrganizerOwnership` | `src/domain/organizers/` | Organizer team and ownership management surface |
| `closeOrganizer` | `src/entries/organizers/wiring/closeOrganizer.ts` | Takes an organizer offline for good when its owner closes it, once no guest or member is owed anything. |
| `setOrganizerHostPermissions` | `src/domain/organizers/manageOrganizerTeam.ts` | Owner-only: saves what one host may do, and what their connected agents may do within that |
| `followOrganizer` / `unfollowOrganizer` / `setOrganizerNotificationPreference` | `src/domain/organizers/` | Follow/unfollow an organizer and manage follower notifications |
| `getFollowerUpdateAllowance` | `src/domain/messaging/organizerPosts.ts` | How many follower updates an organizer has left this week, and how many of them can also go out on WhatsApp |
| `createOrganizerPost` | `src/domain/messaging/` | Moderated, idempotent organizer follower update with quota, durable delivery operation and bounded immediate fan-out |
| `sendWeeklyRoundup` | `src/domain/messaging/weeklyRoundup.ts` | On Thursday at 6 pm city time, tells guests who asked for it what is on in their city in the next week, by push and in Activity |
| `requestOrganizerClaim` / `adminDecideOrganizerClaim` | `src/domain/organizers/organizerClaims.ts` | Canonical organizer claim submission and audited admin decision; approval itself is `prepareOrganizerClaimApproval` in `src/domain/organizers/organizerClaimApproval.ts` |
| `getOrganizerClaimVerificationOptions` / `startOrganizerClaimVerification` | `src/domain/organizers/organizerClaimVerification.ts` | Which proofs a listing offers, and a 30-minute claim code bound to one listing and account; Instagram stays off until `CATCH_INSTAGRAM_CLAIMS_ENABLED` |
| `confirmOrganizerClaimVerification` | `src/domain/organizers/organizerClaimVerification.ts` | Checks the listing's public Luma calendar for the attempt's `catch-<code>` marker through the guarded page fetcher; a match approves the claim. Hidden while page fetching is off |
| `instagramClaimWebhook` | `src/domain/organizers/instagramClaimWebhook.ts` | Meta webhook for direct messages to Catch's Instagram account: signed, once per message, rate-limited per sender; a code from the listing's own account approves the claim |
| `startOrganizerConversation` | `src/clubs/organizerHostConversations.ts` | Start or resume a viewer conversation with an organizer |
| `sendEventBroadcast` | `src/domain/events/` | Host-only, event-scoped Activity and preference-gated push broadcast with an idempotent receipt and organizer Sends projection |
| `importEventAttendees` / `markEventAttendeeAttendance` | `src/domain/bookings/eventAttendees.ts` | Import or manually add an external roster and manage operational check-in without Consumer booking |
| `recordEventDoorPayment` | `src/domain/bookings/recordEventDoorPayment.ts` | Record cash or a referenced transfer staff took from one attendee at the door, once per device operation id |
| `registerPublicEvent` | `src/domain/bookings/eventAttendees.ts` | Phone-OTP public registration for profile-optional, free, open-admission events |
| `createEventRosterHandoff` | `src/domain/bookings/eventRosterHandoffs.ts` | Create a short-lived, capability-bound email or WhatsApp roster-forwarding handoff for a Host event |
| `setEventAssistanceSetting` | `src/domain/live/eventSuccess/operations/policySettingsHandlers.ts` | Manager-owned typed event defaults and group overrides with source/revision checks; saving a preference does not execute it |
| `getEventAssistanceRuntimeConfig` / `setEventAssistanceRuntimeConfig` | `src/domain/live/eventSuccess/operations/runtimeConfigHandlers.ts` | Manager-owned event automation configuration and pause, with current source/revision checks and immediate queued-send revocation; the read serves the sender picker's pages (the console listens to `hostEventRuntimeViews` for the configuration) |
| `getEventAssistanceParticipation` / `setEventAssistanceParticipation` | `src/domain/live/eventSuccess/operations/participationHandlers.ts` | Current participation and explicit break, departure or re-entry for an organizer manager or the server-linked guest; revision/source fenced and independent of attendance. |
| `resolveEventAssistanceCase` | `src/domain/live/eventSuccess/operations/hostCasesHandlers.ts` | Revision-fenced resolution, decline, or handoff to a current organizer manager, with replay receipts in `commandReceipts`; does not message guests or change attendance. |
| `getEventAssistanceHostGuests` | `src/domain/live/eventSuccess/operations/hostGuestsHandlers.ts` | Manager-only, read-only assistance state for 1–50 explicitly selected attendees; preserves participation, check-in, guest intention and work status as separate facts without enrolling guests or sending messages. |
| `resolveEventAssistanceAccountability` | `src/domain/live/eventSuccess/operations/accountabilityHandlers.ts` | Visit-bound sweep or explicit checkpoint-departure disposition using the shared attendee record; scoped authority, original roster/visit evidence and replay receipts in `commandReceipts`. |
| `getEventAssistanceGroupStaff` / `setEventAssistanceGroupStaff` | `src/domain/live/eventSuccess/operations/groupStaffHandlers.ts` | Manager-owned lead, pacer and sweep duties on the event staff record; independent expiry and scoped progress authority |
| `getEventGroupDuties` | `src/domain/live/eventSuccess/operations/groupDutyBoardHandlers.ts` | A staff member's own read of the groups they hold a live duty for: progress and checked-in guests by name, nothing about other groups |
| `transferEventAssistanceGroup` | `src/domain/live/eventSuccess/operations/membershipHandlers.ts` | Apply typed placement/handover decisions to one guest's group with current scoped staff authority. |
| `onHostGuestViewPlanChanged` / `onHostGuestViewGuestChanged` / `onHostGuestViewMembershipChanged` / `onHostGuestViewStaffGrantChanged` / `onHostGuestViewSettingChanged` / `onHostGuestViewRuntimeChanged` | `src/surfaces/host/hostReadModels/guestViewTriggers.ts` | Write the live console's accountability, membership, assistance setting and automation views ahead of time; managers listen to them under rules |
| `recordEventAssistanceCheckpoint` | `src/domain/live/eventSuccess/operations/checkpointHandlers.ts` | Scoped checkpoint observations against an immutable departure roster; partial reports, explained corrections, current-visit checks and durable receipts. |
| `reassignEventAssistanceCheckpointReporter` | `src/domain/live/eventSuccess/operations/checkpointReporterHandlers.ts` | Manager-only transfer of an outstanding reporter to current scoped staff, preserving the original deadline and immutable assignment history. |
| `setEventAssistanceCheckpointCloseout` | `src/domain/live/eventSuccess/operations/checkpointCloseoutHandlers.ts` | Current responsible reporter or manager reviews a closeout or reopening with full immutable report/disposition proof, without claiming arrival. |
| `getEventAssistanceDepartureRoster` | `src/domain/live/eventSuccess/operations/departureRosterHandlers.ts` | Read-only review of explicitly selected checked-in guests; current pace-group membership when scoped, source-fenced selection for atomic departure capture. |
| `confirmEventAssistanceDeparture` / `changeEventAssistanceRoute` | `src/domain/live/eventSuccess/operations/groupProgressHandlers.ts` | Lead/pacer revision-fenced departure confirmation, and manager-only route recovery against opaque current alternatives; no message sending, event-setup mutation, or attendance mutation |
| `getEventAssistanceGuestView` / `submitEventAssistanceGuestChoice` | `src/domain/live/eventSuccess/operations/guestHandlers.ts` | Read current event instructions through a scoped guest grant and atomically record an approved reply with its intention or help-case effect |
| `getEventRuntimeBootstrap` / `claimEventRuntimeAccess` / `submitEventRuntimeProfile` / `checkInEventRuntime` / `approveEventRuntimeClaim` | `src/domain/live/eventSuccess/eventRuntime.ts` | Run the no-download attendee bootstrap, verified roster claim or Host approval, event-scoped intake, and check-in workflow |
| `requestEventRuntimeHostHelp` | `src/domain/live/eventSuccess/eventRuntimeHostHelp.ts` | Let a ready no-download participant open an event-lead help case the live console reads |
| `onEventRuntimeParticipantWritten` | `src/domain/live/eventSuccess/operations/runtimeRequiredDataTrigger.ts` | Create a source-fenced typed request for current missing event-runtime fields; bootstrap/profile submission own guest projection and completion |
| `createEventRehearsal` / `getEventRehearsalBootstrap` / `updateEventRehearsalSetup` / `controlEventRehearsal` / `controlEventRehearsalSpatial` / `injectEventRehearsalBehavior` / `resetEventRehearsal` / `rotateEventRehearsalGuestLink` / `getEventRehearsalGuestBootstrap` / `submitEventRehearsalGuestAction` / `completeEventRehearsal` / `exportEventRehearsalReproduction` | `src/domain/live/eventRehearsal/` | Create and operate an isolated, deterministic Host dress rehearsal plus its anonymous synthetic-guest phone view, including source-fenced practice required-data prompts with no stored profile values |
| `createEventVenueSession` | `src/domain/events/venueSessions.ts` | Create a short-lived signed venue session for attendee self-check-in |
| `heartbeatEventSuccessPresence` | `src/domain/live/eventSuccess/presence.ts` | Record attendee liveness; managers list heartbeats under rules and derive presence on the phone |
| `resolveEventSuccessLateArrival` | `src/domain/live/eventSuccess/lateArrivals.ts` | Record a revision-fenced Host resolution for a late or returning attendee |
| `getEventMessagePreference` / `setEventMessagePreference` / `listEventMessagePreferences` / `getEventMessageWithdrawal` / `withdrawEventMessage` | `src/domain/live/eventSuccess/operations/eventMessagePreferenceHandlers.ts` | One callable per event-day consent action for SMS, RCS and WhatsApp (issue #2494 step 2), each taking `{channel, request}`: verified guests list, read and explicitly grant or withdraw a channel's event preference, and a message link reads or withdraws its original consent. The channel's own handler validates the request, rate-limits and answers exactly as the 15 per-channel callables these replaced |
| `getEventAssistanceParticipantContext` | `src/domain/live/eventSuccess/operations/participantContext.ts` | Resolve one authenticated guest's canonical attendee identity without inferring it from a booking or exposing candidate records |
| `repairEventAssistanceDelivery` | `src/domain/live/eventSuccess/operations/hostDeliveriesHandlers.ts` | Apply typed, revision-fenced repair commands without treating uncertain outcomes as non-delivery |
| `onHostMovementViewPlanChanged` / `onHostMovementViewProgressChanged` / `onHostMovementViewRosterChanged` / `onHostMovementViewCheckpointChanged` / `onHostMovementViewGuestChanged` / `onHostMovementViewMembershipChanged` / `onHostMovementViewStaffGrantChanged` | `src/surfaces/host/hostReadModels/movementViewTriggers.ts` | Write the live console's group progress, departure and checkpoint views ahead of time; managers listen to them under rules |
| `exportEventReport` | `src/surfaces/host/hostReadModels/exportEventReport.ts` | Make one event's guest list (any organizer manager) or payments (the owner alone) as the CSV the Host app shares, from the same reports connected agents read |
| `getEventAttendanceDisposition` / `recordEventNoShow` | `src/domain/live/attendanceDispositionHandlers.ts` | Review one guest's attendance closeout and explicitly record a source-fenced no-show with an immutable receipt |
| `getEventRehearsalMovement` | `src/domain/live/eventRehearsal/handlers.ts` | Read rehearsal-owned departure, route-decision and checkpoint progress for the shared Event Success runtime |
| `managePaymentRoutingPolicy` | `src/domain/payments/managePaymentRoutingPolicy.ts` | Finance/Admin Owner reads or revision-fenced replacement of app defaults and organizer overrides, separately for form fees, event admission and host memberships (the money flow). Audited configuration only; adapter readiness and frozen payment bindings remain checkout requirements. |
| `manageCommercialTerms` | `src/domain/payments/commercialTerms/manageCommercialTerms.ts` | Finance/Admin Owner reads or revision-fenced replacement of the platform commercial terms or an organizer's sparse override, with a reason, immutable revision history and audit log. New payments freeze the resolved terms. |
| `adminListCommercialTerms` | `src/surfaces/admin/commercialTerms/adminListCommercialTerms.ts` | Finance/Admin Owner read-only Admin listing of the platform terms, one scope's recent revisions, organizer overrides and an organizer name search. |
| `adminReviewEventMessagingBudget` / `adminDecideEventMessagingBudget` / `adminApplyEventMessagingBudget` | `src/surfaces/admin/eventMessagingBudgetReview.ts`, `src/surfaces/admin/eventMessagingBudget.ts`, `src/surfaces/admin/eventMessagingBudgetApplication.ts` | Finance/Admin Owner review of exact runtime, sender and budget evidence; revision-fenced approve/hold/reject; and atomic staging of approved event and sender-day ceilings in paused state. These callables grant no spending or dispatch authority and do not contact providers or activate workers. |
| `eventAssistanceRcsWebhook` | `src/domain/live/eventSuccess/operations/rcsDeliveryWebhook.ts` | Receive verified, bounded RCS callback evidence through the default-disabled HTTP boundary |
| `onEventAssistanceRcsCallbackCreated` | `src/domain/live/eventSuccess/operations/rcsWebhookProcessing.ts` | Consume private RCS callback evidence using the original dispatch and reply bindings |
| `onAssistanceRcsSenderChanged` / `onAssistanceRcsSubscriptionChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Re-evaluate affected work when RCS authority changes; triggers do not establish permission, spending approval or provider activation |
| `eventAssistanceSmsDeliveryWebhook` | `src/domain/live/eventSuccess/operations/smsDeliveryWebhook.ts` | Dormant, default-disabled GET callback; validates bounded report fields and the per-attempt credential before reconciling delivery. No send, consent or refund authority. |
| `getEventSuccessConversationGraph` / `submitEventSuccessConversationGraph` | `src/domain/live/eventSuccess/conversationGraph.ts` | Read and submit attendee-private, consent-gated conversation outcomes |
| `manageEventEntry` | `src/domain/live/eventEntries.ts` | A guest with a place starts a pair or team, joins one from its link, or leaves it. Members share the entry's id as `arrivalGroup` on `eventAttendees`; only members see each other's names |
| `manageEventContests` | `src/domain/live/eventContests.ts` | The host draws an event's matches or stage turns, shows them, sends them on, settles scores, handles no-shows and reveals judges' marks. Each change plans everything not begun again |
| `reportEventContestResult` | `src/domain/live/eventContests.ts` | Someone in a match enters its score. The same score from both sides is final; different ones wait for the host |
| `saveEventContestMark` | `src/domain/live/eventContestMarks.ts` | A judge gives one entry's stage turn a private mark, which can change until the host reveals the results |
| `manageEventScreenLink` | `src/domain/live/eventScreens.ts` | The host turns the private link to an event's big screen on or off |
| `getEventScreen` | `src/domain/live/eventScreens.ts` | Whoever holds the big screen's link reads the names, schedule, settled scores and final places, never marks |
| `setEventSuccessAccountabilityResolution` | `src/domain/live/eventSuccess/accountability.ts` | Acknowledge the configured completion sweep and resolve checked-in attendees |
| `manageEventApprovalNotifications` | `src/domain/messaging/approvalNotifications/preferences.ts` | Account-bound optional application-update choices and immutable permission receipts |
| `onEventApplicationApprovalNotification` / `onEventApprovalNotificationMessage` / `onEventApprovalWhatsappReceipt` / `retryEventApprovalNotifications` | `src/domain/messaging/approvalNotifications/triggers.ts` | Durable approval jobs, shared outbox, correlated WhatsApp failure fallback, independent email and bounded recovery |
| `reviewOrganizerApplication` | `src/domain/forms/organizerApplications.ts` | Exact-grant-aware, optimistic application review actions |
| `answerOrganizerApplications` | `src/domain/forms/organizerApplicationAnswers.ts` | Answers up to 25 people as the team sorted them: In lets them in, Not now declines. Each is written on their own and reports its own outcome |
| `balanceOrganizerApplications` | `src/domain/forms/organizerApplicationBalance.ts` | Everyone waiting or already in on one form, by the single-choice answer the team chose to count by, with the event's places; can also choose that question |
| `sortOrganizerApplications` | `src/domain/forms/organizerApplicationPiles.ts` | Moves up to 100 waiting applications between the team's shared piles (let in, maybe, not now, to sort) or keeps the team's note on one. Nobody is told and no review status changes |
| `decideOrganizerCommunityMembership` | `src/domain/forms/memberships/communityMembership.ts` | Manager-reviewed, revision-bound native community membership grants and prospective revocation with immutable decision receipts |
| `getHostMembershipSales` | `src/domain/payments/money/membershipSales.ts` | Organizer owner reads what memberships brought in for one month: collected, refunded and how many payments, by currency, from `hostMembershipCharges`. Totals only, never a member. Test-mode charges are left out. |
| `getOrganizerMessageCharges` | `src/domain/payments/money/organizerMessageCharges.ts` | Organizer owner reads what its WhatsApp messages from the platform's number cost, for the host billing website: this cycle, the last one or any dates up to 366 days, by kind, event and day, from `organizerMessageCharges`. Counts and amounts only, never who was messaged |
| `manageOrganizerBillingPlan` | `src/domain/payments/money/organizerBillingPlan.ts` | Organizer owner reads, buys or cancels the tools-only plan on the host billing website (never the native app): a Razorpay payment link on Catch's account for one tools-only fee that prepays the first tools-only cycle; `payment_link.paid` on `razorpayWebhook` activates it; applies from the next billing cycle; cancelling ends it when the cycle under way closes |
| `deliverOrganizerBillNotice`, `retryOrganizerBillNoticesHourly` | `src/domain/payments/money/billNotices.ts` | When staff send or remind a bill, one `organizerBillNotices` row is queued and delivered: email to the owner's verified Auth address (operational notice; Resend credential from a pinned Secret Manager version named in `billingNoticeSettings/platform`, else `notConfigured`) and a host push that says only that a bill was issued. Deferred emails retry hourly; unknown outcomes never resend. Catch→host WhatsApp is not active and not sent |
| `deliverGuestReceipt`, `retryTransactionalMessages` | `src/domain/messaging/guestReceipts/`, `src/domain/messaging/transactional/` | Guest payment and refund receipts on the organizer's behalf, through the messaging bridge: a projection on guestPayments (in dispatchGuestPayments; ticket, offer, form, booking and prepaid membership period payments, `purpose: membership`, live mode only) writes one `guestReceipts` row per receipt and one `deliveryMessages` row per lane (email, WhatsApp), each sent at most once. Off until `GUEST_RECEIPT_EMAIL_ENABLED` or `GUEST_RECEIPT_WHATSAPP_ENABLED` is on (docs/data_contracts.md, Guest Receipts And The Messaging Bridge). What WhatsApp charges for a message from the platform's number is noted for its organizer once the send is accepted and priced by the delivery report, whichever is saved second (`src/domain/messaging/messageCharges/`); the 05:30 India-time run also prices sends of the last 30 days whose report was missed |
| `alertOperatorOnSupportMessage`, `alertOperatorOnSalesLead`, `alertOperatorOnWalkthroughBooking`, `alertOperatorOnOrganizerClaim`, `alertOperatorOnListingRequest`, `summariseOperatorAlertOverflow` | `src/surfaces/host/hostAlerts/runtime.ts` | Staff emails within a minute of a new support conversation, a support message after four quiet hours, a new Meta or website lead, a walkthrough booking, a page claim, or a listing request (court orders included), with what it is, who, the channel, a 140-character preview, the time, when a reply or action is due and an Admin link (no contact details in the subject). Off until `billingNoticeSettings/platform` carries `operatorAlerts` with `enabled: true`; reuses that document's pinned email credential. One `hostOperatorAlerts` receipt per source, so retries never resend; past `hourlyCap` in a clock hour alerts are held and listed in one summary at minute 2 of the next hour |
| `manageHostMembershipProgram` | `src/domain/payments/hostMemberships/program.ts` | Organizer-manager paid membership program: effective money flow, readiness and unavailable reason; enable binds the organizer's own Razorpay account (hostCollected: Subscriptions probe plus merchant webhook) or the Route account (platformSplit); disable, host-wide billing pause/resume |
| `manageHostMembershipPlans` | `src/domain/payments/hostMemberships/plans.ts` | Organizer-manager membership plan list/save/publish/archive; publish creates immutable Razorpay plans per interval |
| `manageHostMembershipCheckout` | `src/domain/payments/hostMemberships/checkout.ts`, `prepaidRuntime.ts` | Member checkout. Subscription billing: cap-reserving prepare returns the Razorpay hosted mandate link; refresh pulls and applies provider state. Prepaid billing (Khalti): prepare opens one period payment in `guestPayments` (`mp_` id, `purpose: membership`) through the shared checkout processor and returns the provider's page (joins hold a plan place, renewals never do; renewal opens 3 or 7 days before the period end); refresh reconciles it, applying the period and its fee-0 `hostMembershipCharges` charge in one transaction or refunding a payment that cannot apply |
| `manageMyHostMembership` | `src/domain/payments/hostMemberships/selfServe.ts` | Member self-serve pause, resume and cancel-at-period-end through the provider, then the membership state machine |
| `manageEventMembershipRules` | `src/domain/payments/hostMemberships/eventRules.ts` | Organizer-manager event membership rules: member price overrides, anchored early-access window, paid-members-only flag |
| `hostMembershipRazorpayWebhook` | `src/domain/payments/hostMemberships/webhook.ts` | HMAC-verified Razorpay subscription webhook for organizer merchant accounts (`?connectionId=`) and the platform account: dedupe receipt, membership state machine, charge ledger with frozen commercial terms, and the platformSplit Route transfer |
| `reconcileHostMembershipCharges` | `src/domain/payments/hostMemberships/charges.ts` | 15-minute retry of pending, failed or unknown-outcome platformSplit membership Route transfers with read-before-resend recovery |
| `reconcileHostMembershipPrepaidPayments` | `src/domain/payments/hostMemberships/prepaidRecovery.ts` | 5-minute bounded recovery of prepaid membership period payments due by `recoveryDueAtMillis` (single-field range): releases expired holds, looks payments up with the provider, applies or refunds them through the shared checkout processor, and watches applied periods for a provider-side refund (sent to review, never shortening the period) |
| `processHostMembershipBillingPause` | `src/domain/payments/hostMemberships/billingPause.ts` | 10-minute paged host-wide billing pause/resume fan-out through the provider |
| `processHostMembershipRenewals` | `src/domain/payments/hostMemberships/renewals.ts`, `src/domain/messaging/hostMembershipRenewals/` | Daily prepaid membership renewal job at 10:00 market local time (runs at the top of every UTC hour and acts only for markets in their 10:00 hour; the time zone comes from the membership's currency through the market catalog). Pages `hostMemberships` by `currentPeriodEndMillis` (one single-field range, 30 days back to 7 ahead) and keeps prepaid ones in memory; applies `prepaid.atPeriodEnd` once the period ends (cancel expires with no grace, member pause, host pause, otherwise renewal due), lapses members still due after the 3-day grace to `expired`/`notRenewed` only while `HOST_MEMBERSHIP_PREPAID_EXPIRY_ENABLED` is on (off: counted, not changed), and enqueues the `hostMembershipRenewalReminder` lead and due reminders once each through the messaging bridge, linking `/app/memberships?m=<id>` (the consumer app's My memberships screen). Reminder lanes are off until `HOST_MEMBERSHIP_RENEWAL_REMINDER_EMAIL_ENABLED` or `HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED` is on |
| `refreshHostMembershipSegments` | `src/domain/audience/hostMemberships/crmRefresh.ts` | Daily bounded CRM trait rebuild so membership and 30/60-day attendance segments stay current |
| `onHostMembershipBenefitUseWritten` | `src/domain/payments/hostMemberships/savingsSummary.ts` | Keeps `savedInPaise` and `memberPricedBookings` on each host membership as member-priced bookings are recorded, released or moved; the dedupe receipt and the totals commit in one transaction |
| `onHostMembershipAudienceProjected` | `src/domain/audience/organizerAudienceProjection.ts` | Projects a member's membership onto linked organizer contacts and rebuilds their CRM traits |
| `createOrganizerForm` / `updateOrganizerFormDraft` / `validateOrganizerFormDraft` / `publishOrganizerForm` / `setOrganizerFormLifecycle` / `duplicateOrganizerForm` / `deleteOrganizerFormDraft` | `src/domain/forms/organizerForms.ts` | Create, edit, validate, publish, duplicate, pause, archive, and safely delete eligible standalone Host forms and drafts |
| `resolvePublicFormDomain` | `src/domain/organizers/customDomains/formDomainHttp.ts` | Public exact-host lookup for custom form domains in the `customDomains` registry (form-target records). Only the trusted operator CLI reserves, verifies, provisions and removes form domains; the lookup exposes only the active form ID after current ownership and DNS checks. Certificate readiness remains a trusted operator action. |
| `getOrganizerDomain` / `requestOrganizerDomain` / `checkOrganizerDomain` / `removeOrganizerDomain` | `src/domain/organizers/customDomains/ownerDomains.ts` | An organizer's page on their own web address (#1110). Managers read it; only the owner adds, checks or removes it. One address per organizer, off until `CUSTOM_DOMAINS_ENABLED` is true. |
| `reconcileCustomDomains` | `src/domain/organizers/customDomains/reconcileDomains.ts` | 15-minute check of saved web addresses: DNS, certificate, grace period and removal at the provider. Does nothing while the feature is off. |
| `promoteFormCommunicationIntent` | `src/domain/forms/organizerFormConsentPromotion.ts` | Rechecks an explicit respondent communication choice before promoting a purpose-bound organizer contact permission. |
| `manageOrganizerFormPaymentConnection` / `organizerFormPaymentOauthCallback` | `src/domain/forms/formPayments/formPaymentHandlers.ts`, `formPaymentTriggers.ts` | Connect organizer Razorpay accounts with one-use OAuth and verified webhooks; secrets stay in the vault |
| `manageOrganizerKhaltiConnection` | `src/domain/payments/khalti/khaltiConnection.ts` | Connect an organizer's own Khalti account with their secret key, checked with Khalti first; the key stays in the vault |
| `manageOrganizerRefunds` | `src/domain/forms/organizerRefunds/manageOrganizerRefunds.ts` | Owner-only list and confirmation of refunds the organizer makes in their own dashboard, where the payment's provider has no refund API; confirming records the refund made outside the provider |
| `prepareOrganizerFormPayment` / `getOrganizerFormPayment` / `findOrganizerFormPayment` / `organizerFormPaymentWebhook` / `onOrganizerFormPaymentWebhook` / `reconcileOrganizerFormPayments` | `src/domain/forms/formPayments/` | Freeze verified form fees, discover account-owned payments, recover merchant checkout, verify captured state, submit atomically or refund invalid/expired reservations |
| `refreshOrganizerFormPaymentTokens` | `src/domain/payments/formPayments/formPaymentTokenRefresh.ts` | Hourly: refreshes ready organizer Razorpay OAuth connections whose access token expires within seven days, or already has, through the credential refresh lease; never resends an uncertain or rejected refresh |
| `organizerRazorpayPartnerWebhook` | `src/domain/payments/formPayments/razorpayAuthorizationRevocation.ts` | Razorpay partner app webhook (#1255): verifies the partner `webhookSecret` (v2 partner config; 503 while unset) and on `account.app.authorization_revoked` marks the account's live connections `needsAttention`/`authorizationRevoked` and pushes the owner. A 401 from an organizer token in checkout does the same |
| `manageEventOfferCheckout` | `src/domain/forms/organizerEventOfferRecipients/recipientCallables.ts` | Guarded manager invitation and OTP recipient claim, owned attempt discovery, checkout and status; same source activation boundary as event offers |
| `reconcileOrganizerEventOfferPayments` | `src/domain/forms/offerPayments/offerPaymentRecovery.ts` | Release expired offer checkout holds independently of provider health, recover frozen Route/OAuth orders, atomically admit verified captures or refund failed fulfillment |
| `onCancelledEventOfferPayments` | `src/domain/forms/offerPayments/offerPaymentCancellationTrigger.ts` | Page all paid admissions after host event cancellation, atomically cancel roster attribution and queue full refunds; preserve settlement leases and explicit review failures |
| `reconcilePublicEventPayments` / `onCancelledPublicEventPayments` | `src/domain/bookings/publicRegistration/recovery.ts` | Recover public checkout, release expired holds, admit verified capture, settle completed events and queue host-cancellation refunds |
| `onCancelledNativeEventRefunds` / `onBookingCancellationRefund` / `recoverNativeCancellationRefunds` | `src/domain/payments/legacyRefunds/recovery.ts` | Stage cancelled-event and late-capture native refunds, recover exact provider attempts and preserve explicit historical/authority review states |
| `getPublicOrganizerForm` / `beginOrganizerFormResponse` / `saveOrganizerFormResponseDraft` / `submitOrganizerFormResponse` / `withdrawOrganizerFormResponse` | `src/domain/forms/organizerForms.ts` | Resolve bounded public form versions and run app-free, revisioned, idempotent respondent draft, submit, and withdrawal workflows |
| `getEventChatAccess` / `updateEventChatAccess` | `src/domain/messaging/chats/eventChatAccess.ts` | Current admission-based room access, explicit join/leave, mute, Host schedule/mode/close/archive; no roster or profile sharing grant |
| `manageEventChatMember` | `src/domain/messaging/chats/manageEventChatMember.ts` | Manager-only revisioned remove/ban/reinstate; reinstatement requires current admission and never auto-joins |
| `sendEventChatMessage` / `setEventChatReaction` / `setEventChatTyping` | `src/domain/messaging/chats/eventChatMessages.ts` | Current-member message writes, payload-bound retries, revision-fenced reactions and expiring typing |
| `listEventChatMessages` | `src/domain/messaging/chats/listEventChatMessages.ts` | Bounded ordered history, current reply resolution and typing hints; server-side block/deletion privacy |
| `actOnEventChatMessage` | `src/domain/messaging/chats/eventChatMessageActions.ts` | Account-bound report/block/remove actions; server-derived targets, current authority and idempotent safety receipts |
| `listEventChatParticipants` | `src/domain/messaging/chats/listEventChatParticipants.ts` | Current joined/claimed participant names and roles; account-bound cursor and bidirectional block filtering |
| `getEventChatProfile` / `getEventChatProfileSharing` / `updateEventChatProfileSharing` | `src/domain/messaging/chats/eventChatProfiles.ts` | Private sharing choices and current admission-protected participant mini profiles; only explicitly selected core and same-organizer applicant fields |
| `grantBookingMessagesPermission` | `src/domain/messaging/participantMessagingPreferences.ts` | A yes to booking messages from our own WhatsApp number, for the signed-in phone number; never a yes to offers |
| `withdrawParticipantMessagingPermission` | `src/domain/messaging/participantMessagingPreferences.ts` | Sender-specific idempotent WhatsApp permission withdrawals; preserves other senders and SMS |
| `listParticipantActivity` | `src/domain/profiles/participantActivity.ts` | Auth-derived own form submission metadata, exact source/version/deletion proof and bounded subject-bound pagination; no profile claim or admission inference |
| `getParticipantFormPhoto` / `claimParticipantFormProfile` | `src/domain/profiles/` | Verified owner-only metadata-free private photo preview and explicit revision-fenced claim; no event admission or sharing grant |
| `onParticipantFormProfileViewProposalChanged` / `onParticipantFormProfileViewCardChanged` / `onParticipantIntakeProfileViewChanged` | `src/domain/profiles/participantFormProfileViewTriggers.ts` | Write each guest's own form profile review rows (`participantFormProfileViews`) and intake revision view (`participantIntakeProfileViews`) from proposals, responses, organizer cards and intake profiles |
| `createOrganizerFormAssetIntent` / `finalizeOrganizerFormAsset` | `src/organizers/organizerFormAssets.ts` | Authorize and finalize form/version/question-scoped respondent uploads without exposing raw Storage authority |
| `createOrganizerFormShareLink` | `src/organizers/organizerFormDistribution.ts` | Create opaque attributed links and return canonical link, QR, print, and embed assets for a published form |
| `listOrganizerFormResponses` / `getOrganizerFormResponseDetail` | `src/domain/forms/organizerFormOperations.ts` | Page, inspect, and aggregate immutable form responses through organizer-authorized projections without screen-time response scans |
| `requestOrganizerFormExport` | `src/domain/forms/organizerFormExports.ts` | Create an auditable asynchronous CSV or XLSX export request with a bounded, expiring result |
| `createOrganizerFormAutomation` / `setOrganizerFormAutomationState` | `src/domain/messaging/organizerFormAutomations.ts` | Create or edit organizer-wide or form-scoped revisioned rules, delays, signed webhooks and approved message recipes; pause rules and page through sanitized run receipts (the list for older Host builds; current builds read the automation views, retire-later) |
| `previewOrganizerFormConversion` / `convertOrganizerFormResponse` | `src/domain/forms/organizerFormConversions.ts` | Preview and apply reviewed, idempotent response conversions into authorized application, CRM, or event-roster records |
| `onHostRosterInsightTraitsChanged` / `onHostRosterInsightBookingPaymentChanged` | `src/surfaces/host/hostReadModels/rosterInsightViewTriggers.ts` | Write manager-only, event-relative customer labels (`hostEventRosterInsightViews`) ahead of time, with per-organizer Catch spend totals (server-only `organizerSpendTotals`) and top-quartile thresholds (`hostOrganizerSpendProjections`); incomplete identity/history fails closed and spend is limited to completed Catch payments |
| `listRemovedOrganizerContacts` / `listOrganizerContactMessages` | `src/domain/organizers/organizerRemovedContacts.ts` / `src/domain/messaging/organizerContactMessages.ts` | People a manager removed, to restore, and the group and automatic messages one person was sent |
| `createOrganizerContact` / `getOrganizerContactDetail` / `mutateOrganizerContact` / `createOrganizerContactNote` / `mutateOrganizerContactNote` / `recordOrganizerContactOutreach` / `exportOrganizerContacts` | `src/domain/audience/organizerContacts.ts` | Search, inspect, manually add, safely update, append/edit author-stamped notes, log manager-asserted outreach attempts, and export the organizer-owned audience directory; notes and outreach never enter exports |
| `startOrganizerContactConversation` | `src/clubs/organizerHostConversations.ts` | Start or resume a conversation with a verified, unambiguous linked organizer contact |
| `mergeOrganizerContacts` / `unmergeOrganizerContacts` | `src/domain/audience/organizerContactMerges.ts` | Reversible manager-reviewed contact identity reconciliation |
| `reviewOrganizerContactMergeCandidate` | `src/domain/audience/organizerContactMergeReview.ts` | Review verified or proposed identity evidence, durably dismiss distinct people, and reopen only the reviewing manager's decision |
| `getOrganizerMessagingSetup` / `completeOrganizerWhatsappConnection` / `syncOrganizerWhatsappTemplates` / `sendOrganizerWhatsappTest` / `disconnectOrganizerWhatsappConnection` | `src/domain/messaging/organizerMessagingSetup.ts` | Connect and verify an organizer-owned Meta WhatsApp sender and synchronize approved templates |
| `upsertOrganizerSavedAudience` / `previewOrganizerSavedAudience` / `archiveOrganizerSavedAudience` | `src/domain/audience/organizerSavedAudiences.ts` | Persist and exactly evaluate Customers-owned reusable CRM audiences through the closed typed predicate vocabulary |
| `prepareOrganizerManualSendTask` / `validateOrganizerManualSendTaskLaunch` / `openOrganizerManualSendTask` / `markOrganizerManualSendTask` / `replanOrganizerManualSendTasks` | `src/domain/messaging/organizerManualSendTasks.ts` | Persist and page host-performed WhatsApp handoffs, revalidate current authority before every external launch, record only device-open and explicit host assertions, and recheck routes without auto-dispatching or clearing work. The list serves older Host builds; current builds read `organizerManualSendTasks` directly under rules (retire-later) |
| `upsertOrganizerCampaign` / `previewOrganizerCampaign` / `approveOrganizerCampaign` / `cancelOrganizerCampaign` / `getOrganizerCampaignReport` | `src/domain/messaging/organizerCampaigns.ts` | Draft, exactly preview, freeze, approve, cancel, and report consent-gated organizer campaigns that reference one saved audience id |
| `sendOrganizerWhatsappReply` | `src/domain/messaging/organizerWhatsappThreads.ts` | Reply to a retained inbound WhatsApp conversation only inside the current customer-service window |
| `dispatchOrganizerCampaign` | `src/domain/messaging/organizerCampaignDispatcher.ts` | Dispatch one approved organizer campaign snapshot |
| `createAttendeeInviteLink` / `getEventInviteLinkToken` / `recordEventShareIntent` / `resolveEventInviteLanding` | `src/domain/events/inviteLinks.ts` | Issue opaque attributable attendee links, record Catch share intent, and resolve verified invite landings |
| `connectOrganizerLumaProvider` / `listOrganizerLumaEvents` / `syncOrganizerProviderEvent` / `disconnectOrganizerProvider` | `src/domain/bookings/organizerProviderSetup.ts` | Configure, synchronize, and disconnect supported external booking providers |
| `onHostRequestViewParticipationWritten` / `onHostRequestViewProfileWritten` / `onHostRequestViewContactSummaryWritten` | `src/surfaces/host/hostReadModels/requestViewTriggers.ts` | Write each coming event's join requests and waitlist (`hostEventRequestViews`) for Host Requests |
| `onHostContactDetailViewTraitsWritten` / `onHostContactDetailViewMergeReceiptWritten` | `src/surfaces/host/hostReadModels/contactDetailViewTriggers.ts` | Write each shown contact's traits, revenue, newest event rows and active merges (`hostContactDetailViews`) for the Host person page and its undo merge |
| `onHostApplicationDetailViewImportedResponseWritten` / `onHostApplicationDetailViewOriginWritten` / `onHostApplicationDetailViewMembershipWritten` | `src/surfaces/host/hostReadModels/applicationDetailViewTriggers.ts` | Write each application's manager review detail (`hostApplicationDetailViews`), exactly as `getOrganizerApplicationDetail` returns it |
| `onHostAudienceSourceViewApplicationFormChanged` | `src/surfaces/host/hostReadModels/crmViewTriggers.ts` | Rewrites an organizer's audience sources when an imported application form is made, renamed or deleted |
| `onHostAudienceSourceViewVersionChanged` | `src/surfaces/host/hostReadModels/crmViewTriggers.ts` | Rewrites an organizer's audience sources when a form version is published |
| `onHostAudienceSourceViewTagsChanged` | `src/surfaces/host/hostReadModels/crmViewTriggers.ts` | Rewrites an organizer's audience sources when its manual tag list changes |
| `onHostMergeCandidateViewClaimChanged` | `src/surfaces/host/hostReadModels/crmViewTriggers.ts` | Rewrites the duplicate pairs a verified identity claim names when it conflicts or settles |
| `onHostMergeCandidateViewLinkChanged` | `src/surfaces/host/hostReadModels/crmViewTriggers.ts` | Rewrites a contact's duplicate pairs when one of its identity links changes |
| `onHostMergeCandidateViewDecisionChanged` | `src/surfaces/host/hostReadModels/crmViewTriggers.ts` | Rewrites a pair when it is marked as different people or shown again |
| `onHostFormVersionFilterSourceChanged` | `src/surfaces/host/hostReadModels/formVersionFilterTriggers.ts` | Write each published form version's answer filter options (`hostFormVersionFilters`) for form-scoped response inboxes |
| `onHostFormEditorViewDraftChanged` | `src/surfaces/host/hostReadModels/formViewTriggers.ts` | Rewrites a form's editor view when its draft is saved or deleted |
| `onHostFormAnalyticsViewVersionChanged` | `src/surfaces/host/hostReadModels/formViewTriggers.ts` | Writes a published version's analytics view, privacy threshold applied |
| `onHostFormAnalyticsViewAggregateChanged` | `src/surfaces/host/hostReadModels/formViewTriggers.ts` | Rewrites a version's analytics view when an open, start, submission or withdrawal is counted |
| `onHostFormSourceViewLinkChanged` | `src/surfaces/host/hostReadModels/formViewTriggers.ts` | Rewrites a form's share-link funnel view when a link is made, renamed or counted |
| `onHostWhatsappThreadViewThreadChanged` | `src/surfaces/host/hostReadModels/whatsappThreadViewTriggers.ts` | Write each retained WhatsApp thread's manager inbox summary (`hostWhatsappThreadViews`) from the thread and its contact |
| `onHostSendCampaignChanged` / `onHostSendAnnouncementChanged` / `onHostSendFollowerPostChanged` / `onHostSendFollowerDeliveryChanged` / `onHostSendTemplateChanged` / `onHostSendSavedAudienceChanged` | `src/surfaces/host/hostReadModels/sendSummaryTriggers.ts` | Write one manager Sends row per campaign, announcement and follower update (`hostSendSummaries`), and follow template and saved audience renames |
| `onHostOrganizerBillViewBillChanged` | `src/surfaces/host/hostReadModels/organizerBillViewTriggers.ts` | Write the owner's view of each sent or closed Catch bill (`hostOrganizerBillViews`), exactly the `listOrganizerBills` row |
| `onHostOrganizerBillingViewTermsChanged` | `src/surfaces/host/hostReadModels/organizerAccountViewTriggers.ts` | Rewrite billing views when commercial terms change the trial length (every organizer for the platform terms) |
| `onHostOrganizerBillingViewGrowthChanged` | `src/surfaces/host/hostReadModels/organizerAccountViewTriggers.ts` | Rewrite an organizer's billing view when its first event or first paid booking starts the trial |
| `onHostOrganizerBillingViewPlanChanged` | `src/surfaces/host/hostReadModels/organizerAccountViewTriggers.ts` | Rewrite an organizer's billing view when its plan changes |
| `onHostOrganizerEntitlementViewChanged` | `src/surfaces/host/hostReadModels/organizerAccountViewTriggers.ts` | Write an organizer's plan grants view (`hostOrganizerEntitlementViews`) without admin internals |
| `onHostOrganizerOwnerViewInsightsChanged` | `src/surfaces/host/hostReadModels/organizerAccountViewTriggers.ts` | Rewrite an organizer's owner page view when a day of insights rolls up |
| `onHostOrganizerOwnerViewQuotaChanged` | `src/surfaces/host/hostReadModels/organizerAccountViewTriggers.ts` | Rewrite an organizer's owner page view when a follower message is reserved or given back |
| `onHostOrganizerOwnerViewSenderChanged` | `src/surfaces/host/hostReadModels/organizerAccountViewTriggers.ts` | Rewrite an organizer's owner page view when a WhatsApp sender changes |
| `onHostOrganizerOwnerViewTemplateChanged` | `src/surfaces/host/hostReadModels/organizerAccountViewTriggers.ts` | Rewrite an organizer's owner page view when its follower update template changes |
| `onHostOrganizerJourneyViewClaimChanged` / `onHostOrganizerJourneyViewIntakeChanged` / `onHostOrganizerJourneyViewGrowthChanged` | `src/surfaces/host/hostReadModels/organizerJourneyViewTriggers.ts` | Write each manager's and waiting claimant's own journey of an organizer (`hostOrganizerJourneyViews`), exactly what `listMyOrganizerJourneys` returns them |
| `onHostFormAutomationRuleChanged` / `onHostFormAutomationRunChanged` | `src/surfaces/host/hostReadModels/formAutomationViewTriggers.ts` | Write each automation rule's manager row without its webhook secret (`hostFormAutomationRuleViews`) and each run's row with its rule's name (`hostFormAutomationRunViews`), and follow rule renames |
| `onHostProviderConnectionViewConnectionChanged` | `src/surfaces/host/hostReadModels/providerConnectionViewTriggers.ts` | Write each organizer's manager-safe provider connection rows (`hostProviderConnectionViews`) ahead of time |
| `grantEventStaff` / `revokeEventStaff` | `src/domain/events/eventStaff.ts` | Grant and revoke time-bounded event staff access |
| `heartbeatEventStaffPresence` | `src/domain/events/eventStaffPresence.ts` | Record that a manager or viewRoster staff member is on the door; rows lapse at `expiresAt` (TTL) and door phones list them |
| `getEventTicketCode` / `resolveEventTicketCode` | `src/domain/bookings/eventTicketCodes.ts` | Sign a guest's stateless ticket code with the event-assistance key ring, and resolve a scanned code to its attendee for the door |
| `confirmProgramWhatsapp` | `src/domain/programmes/programWhatsappConfirmation.ts` | The host says once that a program's guests agreed to hear from them on WhatsApp; keeps who, when and the words |
| `createOrganizerProgram` / `updateOrganizerProgram` / `getOrganizerProgram` | `src/domain/programmes/programs.ts` | Manager-owned private program (wedding/offsite) lifecycle and setup overview |
| `getProgramWorkAccess` / `grantProgramStaff` / `revokeProgramStaff` | `src/domain/programmes/programStaff.ts` | Duty- and station-scoped program staff grants and work-shell bootstrap |
| `onHostAssignmentEventGrantChanged` / `onHostAssignmentMembershipChanged` | `src/surfaces/host/hostWork/hostAssignmentViewTriggers.ts` | Write each account's own staff work-list rows (`hostAssignmentViews`) from its programme and event staff grants and team memberships, and follow programme, event and organiser renames |
| `inviteProgramStaff` / `claimProgramStaffInvite` / `revokeProgramStaffInvite` | `src/domain/programmes/programStaffInvites.ts` | Single-use phone-bound staff invites that redeem into station-scoped grants on verified-phone claim |
| `upsertProgramGuest` / `upsertProgramHousehold` / `listProgramHouseholds` | `src/domain/programmes/programGuests.ts` | Person-level program guests and household groupings (no phone-based merging) |
| `listProgramGuestDifferences` | `src/domain/programmes/programGuestDifferences.ts` | Guests whose name, phone or email a later guest list gave differently, with every value to choose from |
| `upsertProgramGuestGroup` / `listProgramGuestGroups` / `deleteProgramGuestGroup` | `src/domain/programmes/programGuestGroups.ts` | Organizer-defined guest group dimensions with denormalized member counts |
| `applyProgramFunctionInvitations` / `recordProgramFunctionRsvp` | `src/domain/programmes/programRsvp/programRsvpCallables.ts` | Function-scoped RSVP invitation application and organizer/host RSVP recording |
| `issueProgramHouseholdRsvpLink` / `getProgramHouseholdRsvpView` / `submitProgramHouseholdRsvp` / `programHouseholdItineraryIcs` | `src/domain/programmes/programRsvp/householdRsvp.ts` | Token-scoped household RSVP: signed link issuance, bounded view, household submission, and ICS itinerary export |
| `upsertOrganizerMoment` / `armOrganizerMoment` / `pauseOrganizerMoment` / `resumeOrganizerMoment` / `runOrganizerMoment` | `src/domain/messaging/moments/momentCallables.ts` | Unified moment lifecycle: draft/arm/pause/resume/list plus requestKey-idempotent manual fire, with approve-the-rule-once semantics |
| `onOrganizerMomentViewChanged` / `onOrganizerMomentRunViewChanged` | `src/domain/messaging/moments/organizerMomentViewTriggers.ts` | Write each event and programme moment's Moments board row (`organizerMomentViews`): the moment, its sent count and next planned run |
| `upsertProgramFunction` / `upsertProgramPickupPoint` / `upsertProgramHotel` / `upsertTransportVendor` | `src/domain/programmes/programResources.ts` | Program functions, pickup stations, hotels, and organizer transport vendors |
| `upsertProgramTravelLeg` / `upsertProgramTravelParty` | `src/domain/programmes/transport/programTravel.ts` | Planner-owned travel legs and ride-together parties |
| `detachProgramTravelLeg` | `src/domain/programmes/transport/programTravelPartyDetach.ts` | Coordinator-only removal of one journey from its ride-together party, fenced by the journey's revision; the party keeps its label and vehicle setting, and a departed sibling does not block it |
| `importProgramManifest` | `src/domain/programmes/programManifestImport.ts` | Preview/commit guest manifest import with externalReference dedup, household/party label matching, and receipt-backed idempotent convergence |
| `importWeddingPhoneContacts` | `src/domain/programmes/programManifestImport.ts` | Wedding-only phone contact preview/commit through the canonical manifest importer; fresh server readiness and current program authority are required |
| `recordProgramDoorJournal` / `createProgramWalkIn` | `src/domain/programmes/doorJournal/` | Durable offline-safe door check-in journal and least-privilege walk-in creation for program function entry points; the door reads `programDoorFunctions`, `programDoorRows` and `programDoorJournalViews` |
| `recordProgramDoorPayment` | `src/domain/programmes/doorJournal/recordProgramDoorPayment.ts` | The program door's version of `recordEventDoorPayment`, for a guest already on that function's list |
| `getProgramAttendanceReport` | `src/domain/programmes/attendanceReportView.ts` | Program-wide attendance report for reconciliationViewer staff, coordinators, and managers: per-function RSVP/door separation plus sorted exception guest ids; fails closed past the read cap |
| `archiveProgram` / `unarchiveProgram` / `anonymizeDueProgramsSweep` | `src/domain/programmes/programRetention.ts` | Manager-owned archive lifecycle with a grace window: unarchive restores the pre-archive status only while no sweep lease is in flight; the scheduled sweep anonymizes due programs with journaled chunked resume |
| `reconcileOrganizerProgramCountsSweep` | `src/domain/programmes/organizerProgramCountTriggers.ts` | Nightly (03:45 IST) recount of every programme view's guest, replied and flying-in counts from `programGuests` and `programTravelLegs`, the backstop for the delta triggers; `tool/data/recompute_organizer_program_counts.mjs` runs the same recount as a backfill |
| `getProgramStakeholderCounts` | `src/domain/programmes/stakeholderCountsView.ts` | Counts-only program overview for stakeholderViewer staff and managers: guest/household headcounts, per-function RSVP/attendance histograms, and hotel-scoped occupancy; no PII crosses |
| `getProgramTransportPlan` / `setProgramTravelReadiness` | `src/domain/programmes/transport/programArrivals.ts` | Station-scoped deterministic grouping suggestions and claim/ready/disruption writes |
| `dispatchProgramTrip` / `markProgramTripArrived` / `voidProgramTrip` | `src/domain/programmes/transport/programDispatch.ts` | Idempotent dispatch with plate/vendor capture and assignment exclusivity, and the trip lifecycle |
| `upsertProgramStay` / `upsertProgramRoomBlock` | `src/domain/programmes/programRooms.ts` | Hotel-scoped room board (blocks with live capacity, stays, unplaced routed guests with block suggestions), revision-fenced stay assignment that re-counts block rollups in-transaction, and coordinator-only block inventory writes |
| `manageProgramLodging` | `src/domain/programmes/programLodgingApi.ts` | Coordinator-scoped lodging setup, membership review and immutable proposals; scoped hotel confirmation and receipt-backed publication to canonical stays |
| `refreshProgramFlightStatuses` | `src/domain/programmes/transport/programFlightRefresh.ts` | A scheduled proximity-tiered sweep that enriches flight legs from AeroDataBox without overwriting observed arrivals |
| `flightAlertWebhook` | `src/domain/programmes/transport/flightAlerts.ts` | Receive AeroDataBox flight-alert pushes against a URL-secret-gated endpoint; applies updates through the same write-back guards as polling and never un-lands a leg |
| `setEventAttendeeAttendance` | `src/domain/bookings/eventAttendees.ts` | Perform revision-safe, replay-safe operational attendance changes |
| `markEventAttendance` | `src/entries/events/wiring/` | Host marks attendance |
| `selfCheckInAttendance` | `src/entries/events/wiring/` | Participant self-check-in with GPS |
| `generateEventSuccessPods` | `src/domain/live/eventSuccess/` | Generate event-success pod suggestions |
| `configureEventAssignmentFeatures` / `previewEventAssignmentFeatures` / `setEventAssignmentFeatureConsent` | `src/domain/live/eventSuccess/assignmentFeatureActions.ts` | Map exact published custom questions to bounded soft matching rules, preview aggregate roster coverage and trusted source labels, and independently grant or withdraw verified respondent answer use. Preview names no participant and shows typed "Other" answers only to a host with the `guests` permission; the sorting is saved in `eventTypedAnswerSortings`, which no client reads; sequence topology is unsupported. |
| `listEventAssignmentFeatureChoices` | `src/domain/live/eventSuccess/assignmentFeatureActions.ts` | Show a verified respondent their own eligible answer labels and retained historical matching grants for withdrawal, including grants whose Host mapping was removed. |
| `generateEventSuccessRotations` / `overrideEventSuccessRotations` | `src/domain/live/eventSuccess/` | Generate or override revision-fenced Host-only rotation drafts |
| `controlEventSuccessLive` / `publishEventSuccessRotationRound` | `src/domain/live/eventSuccess/liveControl.ts` | Revision-fenced live state (incl. pause/resume of the active step) and confirmed, idempotent prepared-round publication |
| `saveEventPlanStep` | `src/domain/live/eventSuccess/planSteps.ts` | Revision-fenced, replay-safe run-of-show step edit (add, edit, remove, reorder) into the plan's `stepOverrides` |
| `saveEventGuestOptions` | `src/domain/live/eventSuccess/guestOptions.ts` | Saves what an event tells its guests by itself, and whether they can add photos. |
| `saveEventSuccessPlanSetup` | `src/domain/live/eventSuccess/saveEventSuccessPlanSetup.ts` | Catch Host's plan setup save: the setup fields, fenced on `updatedAt`, through the shared plan-setup write in `src/domain/live/eventSuccess/planSetup.ts` |
| `setEventCloseOut` | `src/domain/live/eventSuccess/closeOut.ts` | Saves the night's close-out on `eventCloseOuts`; arms or pauses the event-scope thank-you moment |
| `changeEventCrawlStop` | `src/domain/live/eventSuccess/crawlStop.ts` | Changes one crawl stop on the plan and sends one event broadcast under one requestId |
| `upsertEventSuccessLayout` / `getEventSuccessSpatialLayout` / `controlEventSuccessSpatial` | `src/domain/live/eventSuccess/layoutAssets.ts` | Persist reusable room layouts, resolve event spatial state, and control revision-fenced live reveal placement |
| `recordEventSuccessUnitOutcomes` | `src/domain/live/eventSuccess/unitOutcomes.ts` | Record revision-safe unit outcomes used by standings-backed event formats |
| `fetchEventSuccessWingmanCandidates` / `submitEventSuccessWingmanRequest` / `withdrawEventSuccessWingmanRequest` | `src/domain/live/eventSuccess/` | Wingman candidate and request workflow |
| `fetchSwipeCandidates` | `src/domain/connections/matching/` | Resolve privacy-filtered post-event matching candidates without exposing event rosters |
| `setCrossPathsEventConsent` | `src/domain/connections/crossPaths/` | Store or revoke private event-level Cross Paths consent after confirmed booking |
| `getCrossPathsSuggestions` | `src/domain/connections/crossPaths/` | Resolve bounded, consent-safe pre-event Explore suggestions without exposing rosters or private preferences |
| `sendCrossPathsInvitation` / `respondCrossPathsInvitation` / `cancelCrossPathsInvitationOrPlan` | `src/domain/connections/crossPaths/` | Send, answer, or cancel event-scoped invitations, companion holds, and accepted plans |
| `createEventReview` / `updateEventReview` / `deleteEventReview` | `src/domain/reviews/` | Review mutation surface |
| `createPublicOrganizerReview` | `src/domain/reviews/` | Create a review against a canonical organizer; pages show published reviews from their read models |
| `manageWebsiteAccount` | `src/domain/profiles/websiteAccount.ts` | Read or complete the authenticated minimal account with verified phone, optional birth date, revision fencing, own follow state and event age eligibility; an optional read `sections: ["messages"]` returns the website account page's per-organiser message permissions (the page listens to its own plans, follows and reviews) |
| `updateUserProfile` | `src/domain/profiles/` | Profile patch callable with generated contract validation |
| `blockUser` / `unblockUser` | `src/domain/safety/` | Block/unblock another user |
| `requestAccountDeletion` | `src/entries/safety/wiring/` | Anonymize + delete user data |
| `previewAccountDeletion` | `src/entries/safety/wiring/` | Says, before anyone confirms, why a deletion would wait and which organizers it would close; changes nothing |
| `adminListSupportConversations` / `adminGetSupportConversation` / `adminUpdateSupportConversation` / `adminRecordSupportMessage` / `adminListSupportSavedReplies` / `adminUpsertSupportSavedReply` | `src/domain/messaging/supportInbox/adminSupport.ts` | Support inbox for ops: WhatsApp and Instagram messages that are not nominations, and logged emails, as one conversation per person per channel with owner, waiting time, links and saved replies |
| `reportUser` / `reportGuest` | `src/domain/safety/reporting.ts` | File a safety report (guest, or organizer and team); acknowledged at once, deadlines attached, severe reasons restrict at once |
| `adminTakeAccountSafetyAction` / `adminLiftAccountSafetyAction` / `adminListAccountSafetyActions` / `expireAccountSafetyActions` | `src/domain/safety/accountActions.ts` | Warn and restrict (ops), suspend and ban (owner), enforced at sign-in, messaging and booking; suspensions and bans cancel future bookings; expiry every 15 minutes |
| `submitSafetyAppeal` / `adminDecideSafetyAppeal` | `src/domain/safety/safetyAppeals.ts` | One appeal per action, reviewed by someone who did not decide |
| `adminGetSafetySettings` / `adminUpdateSafetySettings` | `src/domain/safety/safetySettings.ts` | Settings → Safety: configurable reasons and rules (owner edits) |
| `adminGetMessagingStops` / `adminUpdateMessagingStops` | `src/domain/messaging/messagingStops.ts` | Settings → Messages: stop a message channel for everyone, or start it again (owner and Admin, audited) |
| `adminGetDiscoverySettings` / `adminUpdateDiscoverySettings` | `src/domain/discovery/discoverySettings.ts` | Settings → Discovery: where organisers on Catch and not on Catch yet appear to guests (owner edits, audited) |
| `manageOrganizerGuestBlock` / `listOrganizerGuestBlocks` | `src/domain/safety/organizerGuestBlocks.ts` | An organizer's own block list, enforced by every booking path |
| `onUserCreatedSafetyScreen` / `onPushInstallationSafetyScreen` / `reconcileBannedIdentityScreens` | `src/domain/safety/bannedIdentities.ts` | Stop new accounts on a banned phone or device and record the attempt; the triggers do not retry, so a nightly pass re-screens the last two days |
| `purgeRetainedSafetyRecords` | `src/domain/safety/safetyRetention.ts` | Delete case records 180 days after account deletion |
| `listSuvbotDemoActions` / `requestSuvbotDemoOperation` | `src/surfaces/ops/demoOps/` | Demo-data operation catalogue and request surface |
| `adminListActionExecutions` | `src/surfaces/admin/adminActionExecutions.ts` | Admin bounded execution-receipt register for catalog-driven action monitoring |
| `adminRecordActionExecution` | `src/surfaces/admin/adminActionExecutions.ts` | Admin append-only bounded execution receipt for catalog-driven actions |
| `adminGrantOrganizerEntitlement` | `src/surfaces/admin/organizerEntitlements.ts` | Admin Owner or Finance grants one organizer entitlement with an idempotent operation receipt and audit log; grants no dispatch authority |
| `adminRevokeOrganizerEntitlementGrant` | `src/surfaces/admin/organizerEntitlements.ts` | Admin Owner or Finance revokes one existing organizer entitlement grant with an idempotent operation receipt and audit log |
| `getOrganizerEntitlement` | `src/domain/payments/entitlements/organizerEntitlementRead.ts` | Organizer manager reads a bounded entitlement, usage-meter, and SKU catalog projection without admin-only grant details |
| `adminGetAdminUserRoles` | `src/surfaces/admin/adminUserRoles.ts` | Admin-owner exact Firebase Auth uid role lookup |
| `adminListAdminRoleAssignments` | `src/surfaces/admin/adminUserRoles.ts` | Admin-owner bounded role assignment register |
| `adminSetAdminUserRoles` | `src/surfaces/admin/adminUserRoles.ts` | Admin-owner audited Firebase Auth custom-claim assignment |
| `adminGetSafetyTriageDetails` | `src/surfaces/admin/safetyTriage.ts` | Admin read-only normalized safety queue detail |
| `adminAssignSafetyTriageItem` | `src/surfaces/admin/safetyTriage.ts` | Admin audited safety queue assignment |
| `adminDecideSafetyTriageItem` | `src/surfaces/admin/safetyTriage.ts` | Admin audited safety queue reviewed/dismissed decision; tells the reporter it was handled |
| `adminGetAccessApplicationDetails` | `src/surfaces/admin/accessApplications.ts` | Admin read-only launch access application detail and overlap signals |
| `adminGetOrganizerClaimRequestDetails` | `src/surfaces/admin/organizerClaimReview.ts` | Admin pending organizer claim queue and review-safe evidence detail |
| `adminSetOrganizerIndexStatus` | `src/surfaces/admin/organizerIndexing.ts` | Admin audited organizer index/noindex publishing decision |
| `adminListEventDetails` | `src/surfaces/admin/eventDetails.ts` | Admin canonical `events/{id}` directory for event publishing ops |
| `adminGetEventDetails` | `src/surfaces/admin/eventDetails.ts` | Admin-safe canonical event detail snapshot |
| `adminUpdateEventDetails` | `src/surfaces/admin/eventDetails.ts` | Admin audited safe app-facing event field patch |
| `adminListExternalEventDetails` | `src/surfaces/admin/externalEventDetails.ts` | Admin read-only external event supply list for `externalEvents/{id}` |
| `adminListOrganizerDirectory` | `src/surfaces/admin/organizerDirectory.ts` | Admin Organizers directory: real totals, views, city/kind/claim/mine chips and paging |
| `adminListEventDirectory` | `src/surfaces/admin/eventDirectory.ts` | Admin Events directory: Catch and imported events in one table, with source, view totals and chips |
| `adminGetOrganizerOverview` | `src/surfaces/admin/organizerOverview.ts` | Admin organizer page Overview: facts, Sales owner, terms, payments, journey and upcoming events |
| `adminApproveOrganizerListing` | `src/surfaces/admin/organizerListingApproval.ts` | Admin or owner approve a Supply Intake listing: one audited, idempotent transaction publishes the organizer page unclaimed and noindex (hidden in the app), records the review decision and receipt, links the enquiry it came from, and opens its Sales account, opportunity, tasks and activity. A listing Catch sourced needs the reviewer's formats (written to `publicProfile.formats` and `publicCategoryLabel`) and the programmatic checklist items, may name a cohort (`organizers.listingProgram`, no Sales records unless asked), and is refused while `listingProgramSettings/platform` is paused |
| `adminManageCustomDomains` | `src/surfaces/admin/customDomains/manageCustomDomains.ts` | Admin lists organizers' own web addresses, approves one held for review, and suspends or restores one. Each decision names the exact address and generation and is audited. |
| `adminManageListingProgram` | `src/surfaces/admin/listingProgram/settings.ts` | Ops pause, the owner resumes, programmatic listings (`listingProgramSettings/platform`, audited, revision-checked); also reads the switch and counts live organizers without a format (counts only) |
| `adminGetOrganizerListingReview` | `src/surfaces/admin/organizerListingReviewQueue.ts` | Admin, owner or support read one Supply Intake listing awaiting approval, by its request, for the inbox's approval sheet |
| `adminListInboxItems` | `src/surfaces/admin/inbox/callables.ts` | Admin, owner or support read one page of the Admin inbox (listings, imported events, claims, enquiries, launch access, stuck intake) by scope, type, city and search, with overdue first replies and the week's usual reply time; a sales associate gets host leads and walkthroughs only; oldest first, with real totals per scope and type |
| `adminGetInboxItem` | `src/surfaces/admin/inbox/callables.ts` | Admin, owner or support (or a sales associate, for a host lead, a walkthrough or their own nomination) read one inbox item and its journey, every step it took |
| `adminUpdateInboxItem` | `src/surfaces/admin/inbox/callables.ts` | Admin, owner or support assign, unassign, snooze, wake, dismiss or reopen one inbox item, or record the first reply to someone who wrote in; admin, owner or a sales associate set a lead's follow-up day, and an associate works host leads and walkthroughs only; audited and recorded in its journey |
| `adminListMyNominations` | `src/surfaces/admin/inbox/myNominations.ts` | A sales associate (or ops and the owner) read the organizers they nominated, newest first, published, waiting or stuck, with `count()` totals per filter |
| `adminRecommendOrganizerClaim` | `src/surfaces/admin/organizerClaimRecommendation.ts` | Admin, owner or support recommend approving or rejecting a pending organizer claim; audited; only the owner decides it |
| `adminSearchPeople` | `src/surfaces/admin/peopleSearch.ts` | Admin, owner, support or safety reviewers search people by name, phone or uid in `adminPeopleIndex`; every search and its query is written to `adminAuditLogs` |
| `adminGetListingEventReview` | `src/surfaces/admin/listingEventImports.ts` | Admin, owner or support read one imported event of an approved listing, for the inbox's publish sheet |
| `adminPublishListingEvents` | `src/surfaces/admin/listingEventImports.ts` | Admin, owner or support dry-run or publish chosen imported events of one approved listing as read-only, outbound-only external events; full checklist, per-event resolutions, one transaction and receipt per event |
| `adminListSupplyIntakePolicies` | `src/surfaces/admin/supplyIntakePolicies.ts` | Admin, owner or support read the Supply Intake capabilities that wait for the owner's decision, with the decision and whether the policy file switches each on |
| `adminAiFallbackTestCall` | `src/surfaces/admin/aiFallbackTestCall.ts` | Admin or owner makes one live test call through the try-it AI fallback's federated sign-in (a fixed, fictional guest-mapping request; headers and shapes only), or with `dryRun` only exchanges a token; ignores whether the fallback is on, charges the monthly cap, 5 paid tests per admin per day, audit row marked `test` |
| `adminRefreshOrganizerEvents` | `src/domain/supply/supplyIntake/organizerEventRefresh.ts` | Admin, owner, support or sales staff queue an event refresh for an unclaimed listed organizer, created with its approval; audited, rate-limited and idempotent per caller key |
| `adminSetSupplyNominator` / `adminListSupplyNominators` | `src/domain/supply/supplyIntake/nominators.ts` | Admin or owner registers a sales associate or partner whose WhatsApp or Instagram messages to Catch become organizer nominations, or switches them off; for WhatsApp stores only a hash of the number and its last four digits, for Instagram the public username, audited and rate-limited. Sales staff can list the registry. Messages count only while `SUPPLY_MESSAGE_NOMINATIONS_ENABLED` and the receipt consumers are on, and only while the account keeps its sales role or partner membership |
| `adminNominateOrganizer` | `src/domain/supply/supplyIntake/nominations.ts` | Admin, owner or sales staff nominate an organizer; audited, rate-limited and idempotent per nominator request id. Creates a queued Supply Intake request; nothing is published until staff review the listing. Requires at least one format (never nightlife), carried as Supply Intake categories; refused while programmatic listings are paused |
| `adminTakedownExternalEvent` | `src/surfaces/admin/externalEventTakedown.ts` | Admin audited dry-run/apply takedown of one published external event without deleting its source or publication receipts |
| `adminGetMarketingOpsDashboard` | `src/surfaces/admin/marketingOps.ts` | Admin read-only marketing ops dashboard bridge |
| `adminRecordMarketingReviewDecision` | `src/surfaces/admin/marketingOps.ts` | Admin audited marketing review decision, no publish |
| `adminCreateMarketingContentDraft` | `src/surfaces/admin/marketingOps.ts` | Admin editable marketing draft creation, no post publish |
| `adminListOrganizerDetails` / `adminGetOrganizerDetails` / `adminUpdateOrganizerDetails` | `src/surfaces/admin/organizerDetails.ts` | Admin canonical organizer directory, detail, and audited safe patch surface |
| `getAgentConnection` / `decideAgentConnection` | `src/surfaces/website/commands/agentDoor/callables.ts` | A phone-verified team member reads an agent's pending connection request on the website's consent screen, then approves it for one organizer they manage with the scopes they tick, or denies it; returns the agent's redirect. |
| `listAgentConnections` / `disconnectAgent` | `src/surfaces/website/commands/agentDoor/callables.ts` | The agents connected to the organizers a member manages (the owner sees the whole team's, others their own), and ending one: its next call is refused. |
| `updateAgentConnection` | `src/surfaces/website/commands/agentDoor/callables.ts` | Replaces what one connected agent may do, for the phone-verified member who connected it. Only the organizer's owner can allow sales, the plan and bills. |
| `adminListAgentApps` / `adminSetAgentAppBlock` | `src/surfaces/admin/agentDoor/staffCallables.ts` | Admin Owner sees how many organizers use each agent app, as counts, and blocks one for every organizer with a reason, or unblocks it; audited |
| `adminListAgentFeatureRequests` | `src/surfaces/admin/agentDoor/staffCallables.ts` | Admin Owner reads what organizers' agents reported their tools can't do, newest first, 25 at a time. |
| `askOutmore` | `src/surfaces/website/askOutmore/askOutmore.ts` | Public, App Check. Answers a website visitor's question about hosting from the published pages, with links, or says a person should. Off in `policy.ts`; its own US$20 monthly cap. |
| `adminListAskOutmoreQuestions` | `src/surfaces/admin/askOutmoreQuestions.ts` | Admins read what people asked Ask Outmore, newest first, and what it cost this month. |
| `listAgentActivity` | `src/surfaces/website/commands/agentDoor/callables.ts` | What one connected agent did in the last 30 days, without contents, for the member who connected it or the owner. |
| `listAgentApprovals` / `decideAgentApproval` | `src/surfaces/website/commands/agentDoor/callables.ts` | What a member's own agents ask them to approve, and their answer. Approving runs the command as them, only for the preview they saw. |
| `acceptEventWaitlistOffer` | `src/domain/bookings/waitlistOffers.ts` | A guest takes the place they were offered before it expires. |
| `addEventHostPhoto` | `src/domain/events/eventHostPhotos.ts` | Shares a staged photo from the host, or from a checked-in guest once it is screened, re-encoded without EXIF or location. |
| `adminDecideAccessApplication` | `src/surfaces/admin/accessApplications.ts` | An access reviewer decides one launch access application. |
| `adminDecideOrganizerPolicyGap` | `src/surfaces/admin/organizerPolicyGap.ts` | Records the latest staff decision on a gap in the listing policy. It changes nothing by itself: the policy still has to be updated. |
| `adminGetEventIntakeDashboard` | `src/surfaces/admin/eventIntakeDashboard.ts` | Event intake as Admin shows it, read from completed supply intake runs and their work items. |
| `adminGetHostAnalytics` | `src/domain/insights/analytics/hostAnalytics.ts` | The organizer analytics below, for staff who may read any organizer's. |
| `adminGetOverview` | `src/surfaces/admin/overview.ts` | The counts and short queues on Admin's first page. Restricted guest requests are read only for roles that may see them. |
| `adminGetUserAnalytics` | `src/domain/insights/analytics/userAnalytics.ts` | The personal analytics below, for staff. |
| `adminManageFoundingHostOffers` | `src/domain/payments/foundingHosts/adminManageFoundingHostOffers.ts` | Admin Owner reads every city's founding-host offer, or opens one city and sets its cap (50 decided) and optional deadline; rewrites the public counter. |
| `completeEventSuccessFirstHelloMission` | `src/entries/eventSuccess/wiring/firstHello.ts` | Finishes the caller's First Hello task and marks them as attended. |
| `createEventInviteLink` | `src/domain/events/inviteLinks.ts` | A manager creates an invite link for one event, with its own counters. |
| `createEventWaitlistOffers` | `src/domain/bookings/waitlistOffers.ts` | A manager offers a freed place to chosen people on the waitlist; each offer has a deadline and sends a notification. |
| `createProgramAssetUpload` | `src/domain/programmes/programAssets.ts` | Signs one private programme file upload (guest ID, hamper photo, function photo, cover). |
| `createPromotionKit` | `src/surfaces/website/commands/createPromotionKit.ts` | Command `promotion.create-kit`: one tracked invite link per channel or promoter for an event the caller manages. |
| `sortEventRequests` / `answerEventRequests` | `src/domain/bookings/eventRequestPiles.ts` | Moves people who asked to join between the team's shared piles, and answers up to 25 of them as they were sorted, each with its own outcome |
| `decideEventJoinRequest` | `src/domain/bookings/decideEventJoinRequest.ts` | A manager approves or declines a request to join. A free request is booked at once; a paid one can then be paid for. |
| `decideProgramGuestId` | `src/domain/programmes/guestIds.ts` | Guest relations accept a guest's ID or ask again. |
| `declineEventWaitlistOffer` | `src/domain/bookings/waitlistOffers.ts` | A guest turns down the place they were offered. |
| `deleteEventHostPhoto` | `src/domain/events/eventHostPhotos.ts` | Removes an event photo and its files: any for the host, their own for a guest. |
| `disableEventInviteLink` | `src/domain/events/inviteLinks.ts` | Turns an invite link off: a manager, or the guest who owns a referral link. |
| `planEvent` | `src/surfaces/website/commands/planEvent.ts` | Command `event.plan`: a manager's connected agent, or the manager on the review page, creates or edits a private event, its run settings and its sign-up form from plain fields; it asks for what is missing and refuses a plan that doesn't fit the time. |
| `approveEventPlan` | `src/surfaces/website/commands/approveEventPlan.ts` | Command `event.approve-plan`: a manager approves that plan once; its form opens, the event becomes public and booking opens. |
| `ensureTryItWorkspace` | `src/surfaces/website/commands/ensureTryItWorkspace.ts` | Command `workspace.ensure`: gives a phone-verified caller their one private try-it organizer workspace. |
| `getTryItDrafts` | `src/surfaces/website/commands/tryItDrafts.ts` | What the website's try-it tools made for the caller's phone number, and when it is deleted. Read only. |
| `sendTryItDraftsLink` | `src/surfaces/website/commands/tryItDrafts.ts` | Sends the caller the link to those drafts on WhatsApp. Off until its switch is on. |
| `exploreSearch` | `src/domain/discovery/search/exploreSearch.ts` | Searches organizers and upcoming events through Algolia and returns matching ids. |
| `findClaimableOrganizers` | `src/domain/organizers/phoneLeads/find.ts` | Shadow profiles (off): the "Is this you?" read for Catch Host setup; unclaimed organizers matched to the caller's verified phone, with prefill and missing fields. |
| `followOrganizerByPhone` | `src/domain/organizers/followOrganizerByPhone.ts` | Follows an organizer with only a verified phone number. WhatsApp updates are granted only by their own tick. |
| `getHostAnalytics` | `src/domain/insights/analytics/hostAnalytics.ts` | Totals and trends for the organizers the caller manages; a result is reused for 15 minutes. |
| `getProgramDriverTrip` | `src/domain/programmes/programWebLinks.ts` | A driver's trip through their link: route, car and passengers. |
| `getProgramFamilyView` | `src/domain/programmes/familyView.ts` | The family's counts-only programme view (no names) by a family link. |
| `getProgramGuestIdStatus` | `src/domain/programmes/guestIds.ts` | A household's members with their ID status (names and status only) by its RSVP link. |
| `getProgramHamperWebView` | `src/domain/programmes/hampers.ts` | Porters' hamper list for one hotel by hamperPorter link. |
| `getProgramHotelHandover` | `src/domain/programmes/guestIds.ts` | Hotel front desk rooming list with accepted IDs by hotelHandover link. |
| `getProgramVendorRunSheet` | `src/domain/programmes/programWebLinks.ts` | A vendor's run sheet through their link: the functions in order and their trips. |
| `getUserAnalytics` | `src/domain/insights/analytics/userAnalytics.ts` | Totals, trends and tips from the signed-in person's own activity. |
| `importEventFromLink` | `src/surfaces/website/commands/importEventFromLink.ts` | Command `event.import-from-link`: creates a private draft event in a try-it workspace from one public event page. |
| `importFormFromLink` | `src/surfaces/website/commands/importFormFromLink.ts` | Command `form.import-from-link`: creates a private draft form in a try-it workspace from one public Google Form. |
| `importGuestList` | `src/surfaces/website/commands/importGuestList.ts` | Command `guests.import-list`: reads one guest-list file (CSV, XLSX or vCard) on the server with the converter for its format, reviews it through the host roster intake session and saves exactly the reviewed preview. |
| `importOrganizerFromLink` | `src/surfaces/website/commands/importOrganizerFromLink.ts` | Command `organizer.import-from-link`: fills a try-it workspace from one public link, or routes to an existing listing's claim. |
| `importPastSales` | `src/surfaces/website/commands/importPastSales.ts` | Command `sales.import-past`: reads one past night's guest or sales export into a sales, attendance and fee comparison report, and saves the night as a private past draft event in the try-it workspace. |
| `issueProgramWebLink` | `src/domain/programmes/programWebLinks.ts` | Creates a driver, vendor, hotel, porter or family link. Dispatchers may create driver links; the rest need a manager. |
| `listEventHostPhotos` | `src/domain/events/eventHostPhotos.ts` | Event photos as signed URLs for checked-in guests and the host team. |
| `reportEventHostPhoto` / `showEventHostPhoto` | `src/domain/events/eventPhotoReview.ts` | Reports an event photo, which holds it, and lets the host show it again. |
| `listProgramIdTracker` | `src/domain/programmes/guestIds.ts` | ID tracker: staying guests with ID status and signed images. |
| `manageOrganizerOwnerPage` | `src/surfaces/website/organizerInsights/ownerPage.ts` | Owner view writes: owner links (add, reorder, pin, schedule), the photo order, and Message followers at most twice a calendar month. |
| `markProgramWhatsappThreadRead` | `src/domain/programmes/programWhatsapp/callables.ts` | Marks one programme WhatsApp thread read (the write half of opening it); managers and communications staff; answers the thread's handling and new revision. |
| `overrideEventSuccessGroups` | `src/domain/live/eventSuccess/generateEventSuccessPods.ts` | A manager's own groups, tables or teams replace the suggested ones. |
| `planNight` | `src/surfaces/website/commands/planNight.ts` | Command `night.plan`: plans a night (groups, mixing moment, missions, rehearsal setup) and saves it on a try-it draft event. |
| `prepareEventUpdate` | `src/surfaces/website/commands/prepareEventUpdate.ts` | Command `message.event-update`: previews one update to an event's guests; apply needs a person's approval and sends through `sendEventBroadcast`. |
| `sortTypedAnswers` | `src/surfaces/website/commands/sortTypedAnswers.ts` | Command `groups.sort-answers`: previews how typed "Other" answers would be sorted for groups; apply needs a person's approval and saves through `configureEventAssignmentFeatures`. |
| `previewProgramAssistantReply` | `src/domain/programmes/assistant/preview.ts` | The wedding assistant's Try it: the same policy, fact pack, model and budget as a guest message, nothing sent. |
| `reconcileProgramVendorBill` | `src/domain/programmes/vendorBills.ts` | Reviews, checks, questions or approves a vendor bill against recorded trips. |
| `recordEventInviteLinkOpen` | `src/domain/events/inviteLinks.ts` | Counts one opening of an invite link, once per visitor, and says whether the link still works. |
| `recordOrganizerAnalyticsEvent` | `src/domain/insights/analytics/organizerAnalyticsEvents.ts` | Records one visit or link click on a public organizer page in BigQuery, with no referrer or campaign text. |
| `resolveProgramAlert` | `src/domain/programmes/programLiveBoard.ts` | Staff take, finish or reopen one alert on the live board. |
| `sendProgramWhatsappReply` | `src/domain/programmes/programWhatsapp/callables.ts` | Free-text planner reply inside the 24-hour window, reserved before the Meta call and failing closed; takes the thread over. |
| `setProgramWhatsappThreadHandling` | `src/domain/programmes/programWhatsapp/callables.ts` | Takes a guest thread over from the assistant or hands it back, optionally marking it handled. |
| `setReviewResponse` | `src/domain/reviews/mutateReview.ts` | An organizer's manager adds, changes or removes their reply to a review. |
| `signProgramPhotoUrls` | `src/domain/programmes/photos.ts` | Short-lived signed URLs for programme photos listed from programPhotos, and the cover; signs only this programme's own files. Managers and communications staff. |
| `startEventSuccessFirstHelloMission` | `src/entries/eventSuccess/wiring/firstHello.ts` | Gives a guest their First Hello task when they arrive. |
| `submitProgramGuestId` | `src/domain/programmes/guestIds.ts` | A household saves a member's ID through its RSVP link. |
| `updateProgramAssistantSettings` | `src/domain/programmes/programWhatsapp/callables.ts` | Changes the programme assistant settings under a revision fence; escalation staff must be active programme staff. |
| `upsertProgramHamper` | `src/domain/programmes/hampers.ts` | Marks a room's welcome hamper placed (porter link or hotel desk). |
| `upsertProgramPhoto` | `src/domain/programmes/photos.ts` | Adds or changes a programme photo. |
| `upsertProgramWhatsappCannedReply` | `src/domain/programmes/programWhatsapp/callables.ts` | Adds or changes a saved WhatsApp reply with one text per language. |

A new event chat message alerts the people it is for: an announcement reaches
everyone in the chat, a reply reaches the person it answers, and any other
message alerts each person at most once an hour per chat. The trigger rechecks
admission, membership, room, block, mute, account, push preference and
installations, and skips a message more than 15 minutes old or a chat above
1,000 members. It creates a deterministic hidden `message` Activity receipt
before the push, so a retry never alerts twice. The alert names the event and
never the sender or the text.

### Firestore-triggered

| Function | File | Trigger |
|----------|------|---------|
| `syncPublicProfile` | `src/domain/profiles/` | `users/{userId}` onWrite — mirrors public fields + age gate |
| `syncOrganizerFollowerStats` | `src/clubs/` | `organizerFollowers/{followerId}` onWrite — recomputes canonical follower totals |
| `programTravelLegMoments` | `src/domain/messaging/moments/momentSchedule.ts` | Travel-leg writes emit Moment facts on leg changes |
| `onSalesInboundIntentForIntake` | `src/domain/supply/supplyIntake/nominations.ts` | `salesInboundIntents/{intentId}` onCreate — a website host application, website referral lead or partner nomination that names an organizer or a link also becomes a Supply Intake request (deterministic id, idempotent) |
| `onSupplyIntakeRequestCreated` | `src/domain/supply/supplyIntake/triggers.ts` | `supplyIntakeRequests/{requestId}` onCreate — leases the request, gathers its pages, runs Supply Intake and imports the reviewable listing; searches an unreadable nomination's handle once through SerpApi when `SERPAPI_KEY_VERSION` and the web search decision allow it (`linkSearch.ts`); retries until the third failure |
| `onInstantDraftOrganizerPublished` | `src/domain/supply/instantDrafts/publishOnClaim.ts` | `organizers/{organizerId}` onUpdate: when the owner publishes a try-it workspace page with an applied import from a link, publishes its imported events as the owner through the staff publishing path and its checks. Named for the retired instant-draft tool. |
| `onSupplyIntakeListingApproved` | `src/domain/supply/supplyIntake/eventPublicationTrigger.ts` | `supplyIntakeRequests/{requestId}` onUpdate — when a request is first both completed and approved, publishes the imported events the event publication policy allows; receipts keyed on the request make redelivery replay |
| `syncAlgoliaOrganizerIndex` | `src/domain/discovery/search/` | `organizers/{organizerId}` onWrite — synchronizes organizer discovery search records |
| `syncExternalEventVisibility` | `src/domain/supply/externalEventVisibility.ts` | `organizers/{organizerId}` onWrite — when the organizer's app visibility changes (or it is deleted), sets `discovery.appVisibility` on its `externalEvents` to match, so app discovery never shows an event whose organizer is hidden |
| `onPublicPageExternalEventWritten` / `onPublicPageReviewWritten` | `src/surfaces/website/publicPages/triggers.ts` | `organizers`, `events`, `externalEvents` and `reviews` onWrite — when the changed document's public projection differs, rebuilds its organizer's `organizerPublicPage` and `eventPublicPage` read models (CAT-250); follower-only changes wait for the batched refresh |
| `onPublicPageCustomDomainWritten` | `src/surfaces/website/publicPages/triggers.ts` | `customDomains` onWrite: an organizer's own address that starts or stops serving is on their `organizerPublicPage` within seconds, so a suspended or removed one goes at once (#1110) |
| `onCityPlansOrganizerPageWritten` | `src/surfaces/website/cityPlans/triggers.ts` | `organizerPublicPage` onWrite — rebuilds the `cityPlans` and `organizerDirectory` read models of the city the page left and the city it is in (CAT-260) |
| `onDiscoverySettingsWritten` | `src/surfaces/website/cityPlans/triggers.ts` | `discoverySettings` onWrite — rebuilds every city's `cityPlans` and `organizerDirectory` read models under the new Settings → Discovery rules |
| `onSupplyIntakeRequestWrittenSyncInbox` | `src/surfaces/admin/inbox/triggers.ts` | `supplyIntakeRequests` onWrite — projects the request's listing or stuck item and journey steps into `adminInboxItems` and `adminInboxJourney` |
| `onOrganizerClaimRequestWrittenSyncInbox` | `src/surfaces/admin/inbox/triggers.ts` | `organizerClaimRequests` onWrite — projects the claim's inbox item and journey steps |
| `onSalesInboundIntentWrittenSyncInbox` | `src/surfaces/admin/inbox/triggers.ts` | `salesInboundIntents` onWrite — projects the enquiry's inbox item and journey steps |
| `onAccessApplicationWrittenSyncInbox` | `src/surfaces/admin/inbox/triggers.ts` | `accessApplications` onWrite — projects the launch access item and journey steps |
| `onExternalEventWrittenSyncInbox` | `src/surfaces/admin/inbox/triggers.ts` | `externalEvents` onWrite — projects the imported event's inbox item and journey steps |
| `onWalkthroughBookingWrittenSyncInbox` | `src/surfaces/admin/inbox/triggers.ts` | `walkthroughBookings` onWrite — projects the booking's confirm-on-WhatsApp task (`src/walkthroughs/inbox.ts`) and journey steps |
| `onTakedownRequestWrittenSyncInbox` | `src/surfaces/admin/inbox/triggers.ts` | `takedownRequests` onWrite — projects the listing request's `takedown` task (`src/takedownRequests/inbox.ts`): acknowledge, verify and decide, or decide the appeal, with the next deadline |
| `onSwipeCreated` | `src/domain/connections/matching/` | `profileDecisions/{id}/outgoing/{id}` onCreate — mutual-like → match |
| `onMatchCreated` | `src/domain/connections/matching/` | `matches/{id}` onCreate — FCM push to both users |
| `onEventChatMessageCreated` | `src/domain/messaging/chats/eventChatAlerts.ts` | `eventChatMessages/{messageId}` onCreate — alerts the event chat members the message is for |
| `onMessageCreated` | `src/domain/connections/matching/` | `matches/{id}/messages/{id}` onCreate — unread conversation flag + FCM |
| `onEventSuccessFeedbackWritten` | `src/domain/insights/marketplace/` | Event-success feedback write — recomputes scorecard inputs |
| `onEventSuccessConversationGraphWritten` | `src/domain/live/eventSuccess/conversationGraph.ts` | Aggregates attendee-private conversation outcomes into anonymous Host scorecard counts |
| `onEventSuccessPlanLiveControlUpdated` | `src/domain/live/eventSuccess/rotationDraftTrigger.ts` | Prepares guided-rotation round N+1 asynchronously after live start or round-N publication |
| `syncOrganizerReviewStats` | `src/domain/reviews/` | `reviews/{id}` onWrite — recalculates organizer rating |
| `onBlockCreated` | `src/domain/safety/` | `blocks/{id}` onCreate — closes existing matches |
| `onCrossPathsConsentWritten` | `src/domain/connections/crossPaths/` | Cross Paths consent onWrite — invalidates pending invitations after revocation while preserving accepted intent |
| `onCrossPathsEventWritten` | `src/domain/connections/crossPaths/` | `events/{eventId}` onWrite — invalidates invitations/holds when an event becomes unavailable |
| `onCrossPathsParticipationWritten` | `src/domain/connections/crossPaths/` | `eventBookings/{id}` onWrite — invalidates invitations/holds when participation ends |
| `onEventBookingMirroredToLegacy` | `src/domain/bookings/eventBookingLegacyMirror.ts` | TRANSITIONAL: `eventBookings/{id}` onWrite — copies the booking (or its deletion) to the legacy `eventParticipations/{id}` mirror that released app builds read; removed in phase 2 of the rename |
| `onCrossPathsBlockCreated` | `src/domain/connections/crossPaths/` | `blocks/{id}` onCreate — invalidates invitations/holds and closes accepted event plans |
| `onEventAttendeeAudienceProjected` | `src/domain/audience/organizerAudienceProjection.ts` | Event attendee writes project organizer-scoped contact and attendance history |
| `onContactPermissionAudienceProjected` | `src/domain/audience/organizerAudienceProjection.ts` | Organizer contact permissions (`users/{uid}/contactPermissions`) update consent-safe audience reachability; event documents (`event_{eventId}`, issue #2494) wake live work for each changed event-day channel grant and enqueue approval notifications when the choices change |
| `onOrganizerContactEventEdgeInviteAttributed` | `src/domain/events/eventInviteAttributionProjection.ts` | Verified invite outcomes update contact advocacy evidence |
| `onOrganizerFormResponseAggregated` | `src/domain/forms/organizerFormOperations.ts` | Projects submitted and withdrawn response transitions into precomputed form, source, and question aggregates |
| `onOrganizerApplicationAutomated` / `onOrganizerAttendanceAutomated` | `src/domain/messaging/organizerFormAutomations.ts` | Queues future acceptance and attendance actions from current authorized sources; attendance follow-ups wait for the event end |
| `onOrganizerFormResponseAutomated` | `src/domain/messaging/organizerFormAutomations.ts` | Evaluates enabled versioned form rules once for each submitted or withdrawn response transition and records sanitized action results |
| `onOrganizerFormExportRequested` | `src/domain/forms/organizerFormExports.ts` | Materializes an authorized asynchronous form export and stores a time-bounded download receipt |
| `onEventAssistanceWhatsappEventCreated` | `src/domain/live/eventSuccess/operations/whatsappWebhookProcessing.ts` | Retry-enabled consumer of authenticated delivery and native reply evidence, with independent durable checkpoints and idempotent guest effects |
| `onAssistanceEventChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Relevant event configuration and lifecycle changes enqueue bounded, resumable source work for enrolled live episodes; dormant pending activation |
| `onAssistancePlanChangeChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Immutable event plan changes enqueue policy-bound, bounded operational-notice fanout; dormant pending activation |
| `onAssistanceRosterChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Canonical roster and check-in changes enqueue bounded, resumable source work for enrolled live episodes; dormant pending activation |
| `onAssistanceRuntimeChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Live plan status changes enqueue bounded, resumable source work for enrolled live episodes; dormant pending activation |
| `onAssistanceGuestChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Participation episode and guest reply changes enqueue bounded, resumable source work for enrolled live episodes; dormant pending activation |
| `onAssistanceSettingChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Late-join policy changes enqueue bounded, resumable source work for enrolled live episodes; dormant pending activation |
| `onAssistanceRuntimeConfigChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Runtime configuration or pause wakes existing live work; dormant pending activation |
| `onAssistanceProgressChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Explicitly confirmed group movement enqueue bounded, resumable source work for enrolled live episodes; dormant pending activation |
| `onAssistanceMembershipChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Accepted group and handover changes enqueue bounded, resumable source work for enrolled live episodes; dormant pending activation |
| `onAssistanceMessageChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Late-join delivery and response evidence enqueue bounded, resumable source work for enrolled live episodes; dormant pending activation |
| `onAssistanceBudgetChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | One trigger for every channel's event-day budgets (`eventAssistanceBudgets`; `channel` on each document). Budget changes wake the sender route the document's channel names; event-day consent changes wake guest and delivery work from `onContactPermissionAudienceProjected` (issue #2494). Dormant pending activation |
| `onAssistanceSmsSenderChanged` / `onAssistanceWhatsappSenderChanged` / `onAssistanceWhatsappPolicyChanged` / `onAssistanceWhatsappTemplateChanged` / `onAssistanceWhatsappStopChanged` / `onAssistanceWhatsappSuppressionChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Sender, template and endpoint suppression changes discover bounded event/guest scopes and wake existing assistance work; dormant pending activation |
| `onAssistanceStaffChanged` / `onAssistanceCheckpointChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Current staff changes wake bounded event work; checkpoint report changes wake their original request, including corrections; dormant pending activation |
| `onAssistanceWorkChanged` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Advances due roster, source, operational-notice, guest, delivery or checkpoint work under Operations leases; dormant pending activation |
| `onOrganizerMessagingWebhookEventCreated` | `src/domain/messaging/organizerWhatsappWebhook.ts` | Authenticated provider receipts update campaign delivery projections without retaining message bodies |
| `moderateChatMessage` | `src/domain/safety/moderation/` | `matches/{id}/messages/{id}` onCreate — banned-word filter |
| `dispatchEventAttendees` | `src/entries/events/dispatch/eventAttendees.generated.ts` | The one dispatcher trigger for `eventAttendees/{attendeeId}` (#2451): runs the 9 convergent attendee projections (Host case, delivery, setup, guest, movement, roster insight and attendance report views, the chat directory and guest status rows), registered with `defineProjections`, retried as one event, with a dead letter per projection past one hour. It replaced 9 per-projection triggers (#2451 steps 4a and 4b). |
| `dispatchEvents` | `src/entries/events/dispatch/events.generated.ts` | The one dispatcher trigger for `events/{eventId}` (#2451): runs the 18 convergent event projections registered with `defineProjections` (Host views, chat directory, guest entries and public copy, organizer next event and summary, public pages), retried as one event, with a dead letter per projection past one hour. It replaced 18 per-projection triggers (#2451 steps 3a and 3b), among them `syncOrganizerNextEvent`, which recomputed the organizer's next-event projection and wrote the event's `organizerSummary` on create, an organizer change or a missing summary. |
| `dispatchGuestPayments` | `src/entries/payments/dispatch/guestPayments.generated.ts` | The one dispatcher trigger for `guestPayments/{paymentId}` (#2451): runs the 6 convergent payment projections (the event setup, contact detail, form payment and sale views, guest status rows and event success scorecards); money, refunds, the spend ledger and growth facts stay separate triggers, registered with `defineProjections`, retried as one event, with a dead letter per projection past one hour. It replaced 5 per-projection triggers (#2451 steps 4a and 4b). |
| `dispatchOperationWorkItems` | `src/entries/hostReadModels/dispatch/operationWorkItems.generated.ts` | The one dispatcher trigger for `operationWorkItems` writes (#2451): runs 3 convergent projections registered with `defineProjections`, the same work as `onHostEventDeliveryViewWorkItemChanged`, `onHostMovementViewWorkItemChanged`, `onOrganizerAttentionDeliveryReviewChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchOrganizerApplications` | `src/entries/hostReadModels/dispatch/organizerApplications.generated.ts` | The one dispatcher trigger for `organizerApplications` writes (#2451): runs 4 convergent projections registered with `defineProjections`, the same work as `onGuestEventStatusApplicationWritten`, `onHostApplicationDetailViewApplicationWritten`, `onHostApplicationSummaryChanged`, `onOrganizerAttentionApplicationChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchOrganizerContactEventEdges` | `src/entries/hostReadModels/dispatch/organizerContactEventEdges.generated.ts` | The one dispatcher trigger for `organizerContactEventEdges` writes (#2451): runs 3 convergent projections registered with `defineProjections`, the same work as `onHostContactDetailViewEdgeWritten`, `onHostMergeCandidateViewEdgeChanged`, `onHostRosterInsightEdgeChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchOrganizerContacts` | `src/entries/hostReadModels/dispatch/organizerContacts.generated.ts` | The one dispatcher trigger for `organizerContacts` writes (#2451): runs 6 convergent projections registered with `defineProjections`, the same work as `onHostContactDetailViewContactWritten`, `onHostContactSummaryChanged`, `onHostMergeCandidateViewContactChanged`, `onHostRequestViewContactWritten`, `onHostRosterInsightContactChanged`, `onHostWhatsappThreadViewContactChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchOrganizerFormResponses` | `src/entries/hostReadModels/dispatch/organizerFormResponses.generated.ts` | The one dispatcher trigger for `organizerFormResponses` writes (#2451): runs 3 convergent projections registered with `defineProjections`, the same work as `onHostApplicationDetailViewFormResponseWritten`, `onHostResponseSummaryChanged`, `onParticipantFormProfileViewResponseChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchOrganizerForms` | `src/entries/hostReadModels/dispatch/organizerForms.generated.ts` | The one dispatcher trigger for `organizerForms` writes (#2451): runs 4 convergent projections registered with `defineProjections`, the same work as `onEventGuestEntryFormWritten`, `onHostAudienceSourceViewFormChanged`, `onHostFormEditorViewFormChanged`, `onHostFormSummaryChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchOrganizerPrograms` | `src/entries/programs/dispatch/organizerPrograms.generated.ts` | The one dispatcher trigger for `organizerPrograms/{programId}` (#2451): runs the 8 convergent programme projections (setup, work summary, arrival, hotel inbound, hotel room, WhatsApp setting and thread views, staff assignment rows), registered with `defineProjections`, retried as one event, with a dead letter per projection past one hour. It replaced 8 per-projection triggers (#2451 steps 4a and 4b). |
| `dispatchOrganizers` | `src/entries/organizers/dispatch/organizers.generated.ts` | The one dispatcher trigger for `organizers/{organizerId}` (#2451): runs the 16 convergent organizer projections registered with `defineProjections` (Host views, directory activation, guest entries, public organizer, public pages, and the programme access views' organizer manager flag, which replaced `onProgramAccessViewOrganizerChanged` in #2474 step 3), retried as one event, with a dead letter per projection past one hour. It replaced the 15 per-projection triggers (#2451 steps 2a and 2b), among them `syncPublicOrganizer`, which mirrored the public allowlist into `publicOrganizers/{organizerId}` and rewrote the organizer summary on its events that have not ended. |
| `dispatchProgramGuests` | `src/entries/programs/dispatch/programGuests.generated.ts` | The one dispatcher trigger for `programGuests` writes (#2451): runs 5 convergent projections registered with `defineProjections`, the same work as `onProgramArrivalGuestChanged`, `onProgramDoorGuestChanged`, `onProgramGuestDirectoryGuestChanged`, `onProgramHotelRoomGuestChanged`, `onProgramTripGuestChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchProgramHotels` | `src/entries/programs/dispatch/programHotels.generated.ts` | The one dispatcher trigger for `programHotels` writes (#2451): runs 4 convergent projections registered with `defineProjections`, the same work as `onOrganizerProgramHotelChanged`, `onProgramArrivalHotelChanged`, `onProgramHotelRoomHotelChanged`, `onProgramHotelViewChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchProgramHouseholds` | `src/entries/programs/dispatch/programHouseholds.generated.ts` | The one dispatcher trigger for `programHouseholds` writes (#2451): runs 3 convergent projections registered with `defineProjections`, the same work as `onProgramDoorHouseholdChanged`, `onProgramGuestDirectoryHouseholdChanged`, `onProgramWhatsappThreadViewHouseholdChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchProgramStaffGrants` | `src/entries/programs/dispatch/programStaffGrants.generated.ts` | The one dispatcher trigger for `programStaffGrants` writes (#2451): runs 4 convergent projections registered with `defineProjections`, the same work as `onHostAssignmentProgramGrantChanged`, `onProgramArrivalStaffLabelChanged`, `onProgramDoorStaffLabelChanged`, `onProgramSettingViewGrantChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchProgramTravelLegs` | `src/entries/programs/dispatch/programTravelLegs.generated.ts` | The one dispatcher trigger for `programTravelLegs` writes (#2451): runs 4 convergent projections registered with `defineProjections`, the same work as `onProgramAlertLegChanged`, `onProgramArrivalLegChanged`, `onProgramHotelInboundLegChanged`, `onProgramHotelRoomLegChanged`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `dispatchUsers` | `src/entries/profiles/dispatch/users.generated.ts` | The one dispatcher trigger for `users` writes (#2451): runs 2 convergent projections registered with `defineProjections`, the same work as `onEventChatDirectoryUserWritten`, `onUserWrittenIndexPeople`, retried as one event, with a dead letter per projection past one hour. It replaced those per-projection triggers (#2451 steps 5a and 5b). |
| `onEventChatDirectoryMembershipWritten` | `src/domain/messaging/chats/eventChatDirectory.ts` | Rebuilds the person's `eventChatDirectoryEntries` row when their chat membership changes |
| `onEventChatDirectoryParticipationWritten` | `src/domain/messaging/chats/eventChatDirectory.ts` | Rebuilds the guest's chat directory row when their booking status changes |
| `onEventChatDirectoryRoomWritten` | `src/domain/messaging/chats/eventChatDirectory.ts` | Rebuilds every chat directory row of an event when its room revision moves |
| `onEventChatSignalMembershipWritten` | `src/domain/messaging/chatSignals/eventChatSignals.ts` | `eventChatMemberships` writes: tells open apps that who is in the chat changed. The signal holds no names. |
| `onEventChatSignalRoomWritten` | `src/domain/messaging/chatSignals/eventChatSignals.ts` | `eventChatRooms` writes: tells open apps that access to the chat changed. The signal holds no message text or names. |
| `onEventInviteLinkWritten` | `src/domain/insights/marketplace/eventSuccessScorecards.ts` | `eventInviteLinks` writes: refreshes the event's scorecard. |
| `onEventParticipationWritten` | `src/domain/insights/marketplace/eventSuccessScorecards.ts` | Roster writes that change demand, attendance or which invite brought the guest: refresh the event's scorecard. |
| `onEventWaitlistOfferWritten` | `src/domain/insights/marketplace/eventSuccessScorecards.ts` | Waitlist offer writes: refresh the event's scorecard. |
| `onFoundingHostOrganizerWritten` | `src/domain/payments/foundingHosts/foundingHostTriggers.ts` | When an organizer gains an owner, takes the next founding place in its city (capped in one transaction, one per owner per city) and writes the 90-day trial into its commercial terms override. |
| `onGuestEventStatusOfferRecipientWritten` | `src/domain/discovery/guestEvents/triggers.ts` | Rebuilds the recipient's `guestEventStatuses` row when an offer invitation changes |
| `onGuestEventStatusParticipationWritten` | `src/domain/discovery/guestEvents/triggers.ts` | Rebuilds the guest's `guestEventStatuses` row when their Catch booking status changes |
| `onHostEventAttendanceReportDispositionWritten` | `src/surfaces/host/hostReadModels/attendanceReportViewTriggers.ts` | Rebuilds the close-out attendance report view when a no-show is recorded or cleared. |
| `onOrganizerProgramGuestCountChanged` | `src/domain/programmes/organizerProgramCountTriggers.ts` | Moves a programme view's guest and replied counts by a guest write's delta, once per event and only after the last recount |
| `onOrganizerProgramPickupPointChanged` | `src/domain/programmes/organizerProgramViewTriggers.ts` | Rewrites the setup view of a pickup point's programme when the point changes |
| `onOrganizerProgramTravelLegCountChanged` | `src/domain/programmes/organizerProgramCountTriggers.ts` | Moves a programme view's flying-in count when an inbound journey is added, removed or enters or leaves no-show |
| `onProgramAlertResolutionChanged` | `src/domain/programmes/programLiveBoardViewTriggers.ts` | Merges a taken, finished or deleted alert resolution into its live board alert |
| `onProgramAlertSendChanged` | `src/domain/programmes/programLiveBoardViewTriggers.ts` | Rewrites a live board alert when a staff attention send fires |
| `onProgramArrivalPartyChanged` | `src/domain/programmes/programArrivalViewTriggers.ts` | Rewrites the rows of a travel party's journeys when its label or members change |
| `onProgramDepartureStayChanged` | `src/domain/programmes/programArrivalViewTriggers.ts` | Rewrites a guest's departures row at a hotel when their stay's room or status changes |
| `onProgramDoorJoinChanged` | `src/domain/programmes/programDoorViewTriggers.ts` | Rewrites a guest's door row when their attendance or RSVP at a function changes |
| `onProgramDoorJournalChanged` | `src/domain/programmes/programDoorViewTriggers.ts` | Rewrites a door journal entry's view when it appears or is anonymized |
| `onProgramGuestDirectoryFunctionGuestChanged` | `src/domain/programmes/programGuestDirectoryViewTriggers.ts` | Rewrites the guest directory row of the guest a function RSVP or attendance row names |
| `onProgramGuestDirectoryGroupChanged` | `src/domain/programmes/programGuestDirectoryViewTriggers.ts` | Rewrites a guest group's guest directory row |
| `onProgramGuestWhatsappEndpointWritten` | `src/domain/programmes/programWhatsapp/endpointIndex.ts` | Keeps programWhatsappEndpointIndex current when a guest's phone or household changes. |
| `onProgramHotelInboundPartyChanged` | `src/domain/programmes/programTripViewTriggers.ts` | Rewrites the hotel inbound rows of a travel party's journeys when its label or members change |
| `onProgramHotelRoomBlockChanged` | `src/domain/programmes/programHotelRoomViewTriggers.ts` | Rewrites a hotel's room board when one of its room blocks changes |
| `onProgramHotelRoomStayChanged` | `src/domain/programmes/programHotelRoomViewTriggers.ts` | Rewrites a hotel's room board when a stay there changes |
| `onProgramHouseholdWhatsappEndpointWritten` | `src/domain/programmes/programWhatsapp/endpointIndex.ts` | Keeps programWhatsappEndpointIndex current when a household's primary phone changes. |
| `onProgramPickupPointViewChanged` | `src/domain/programmes/programWorkViewTriggers.ts` | Rewrites a pickup point's work shell label when it changes |
| `onProgramSenderViewConnectionChanged` | `src/domain/programmes/programWhatsapp/settingViewTriggers.ts` | Rewrites the sender view of every programme of an organizer when one of its WhatsApp senders changes |
| `onProgramSettingViewSettingsChanged` | `src/domain/programmes/programWhatsapp/settingViewTriggers.ts` | Rewrites a programme's assistant settings view when its settings are saved |
| `onProgramTripViewChanged` | `src/domain/programmes/programTripViewTriggers.ts` | Rewrites a transport trip's view when it is created, arrives, is cancelled or voided |
| `onProgramVendorViewChanged` | `src/domain/programmes/programArrivalViewTriggers.ts` | Rewrites a vendor's per-programme views when its name, active flag or bound programmes change |
| `onProgramWhatsappInboundMessageCreated` | `src/domain/programmes/programWhatsapp/inboundTrigger.ts` | Runs the wedding assistant (handleProgramWhatsappInbound) for each stored inbound guest message; replies through sendProgramServiceReply or passes the thread to the planner. |
| `onProgramWhatsappThreadViewThreadChanged` | `src/domain/programmes/programWhatsapp/threadViewTriggers.ts` | Rewrites a thread's inbox view when its message, handling, language or read state changes |
| `onSalesRelationshipPhoneLeads` | `src/domain/organizers/phoneLeads/sync.ts` | Shadow profiles (off): records sales CRM phone endpoints against their organizer, hashed. |
| `onSavedEventCardCreated` | `src/domain/discovery/guestEvents/triggers.ts` | Writes a new saved-event edge's list card from its event |
| `syncAlgoliaEventIndex` | `src/domain/discovery/search/algoliaExploreIndex.ts` | `events` writes: brings the event's search record in line with its current state, or removes it when it is hidden. |
| `syncHostProfile` | `src/domain/profiles/syncPublicProfile.ts` | `hostProfiles` writes: updates that host's name and photo on their organizers from the current profile; safe to retry. |

### Scheduled

| Function | File | Schedule |
|----------|------|----------|
| `organizerMomentSweep` | `src/domain/messaging/moments/momentSchedule.ts` | Every 5 minutes — provisions default event-start reminder Moments and fires due runs |
| `expireCrossPathsInvitations` | `src/domain/connections/crossPaths/` | Every 15 minutes — expires stale pending Cross Paths invitations |
| `expireCrossPathsPairHolds` | `src/domain/connections/crossPaths/` | Every 5 minutes — releases expired companion reservations and invalidates their invitation receipt |
| `retryOrganizerAutomations` | `src/domain/messaging/organizerFormAutomations.ts` | Every minute — resumes due automation runs and expired leases with bounded retries and per-action deduplication |
| `dispatchScheduledOrganizerCampaigns` | `src/domain/messaging/organizerCampaignDispatcher.ts` | Dispatches due, approved organizer campaign snapshots |
| `rebuildCityPlansHourly` | `src/surfaces/website/cityPlans/triggers.ts` | Hourly, rebuilds every city's `cityPlans` and `organizerDirectory` read models so plans move into and out of the 14-day window and the 30-day and format page counts stay current (CAT-260) |
| `wakeSnoozedInboxItemsEvery30Minutes` | `src/surfaces/admin/inbox/triggers.ts` | Every 30 minutes, puts snoozed inbox items whose snooze ended back in the inbox |
| `reconcileAdminInboxNightly` | `src/surfaces/admin/inbox/triggers.ts` | Nightly (03:10 India time), re-projects every inbox source and the people index from their documents; idempotent, so it changes only what a failed trigger missed (the inbox and people triggers are not retried) |
| `refreshPublicPageFollowers` | `src/surfaces/website/publicPages/triggers.ts` | Every 30 minutes, rebuilds the public pages of organizers whose follower count changed |
| `reconcilePublicPages` | `src/surfaces/website/publicPages/triggers.ts` | Daily, rebuilds every organizer's public page read models, so ended events move to past moments and missed changes heal |
| `dispatchPendingOrganizerFollowerUpdates` | `src/domain/messaging/organizerPostDelivery.ts` | Every 5 minutes — resumes pending or expired-lease follower Activity delivery without duplicate push attempts, and tells followers about a new event at 8 am where they live if it was created at night |
| `expireEventRehearsals` | `src/domain/live/eventRehearsal/` | Hourly deletion of expired rehearsal sessions and isolated child projections |
| `evaluateDueEventAssistanceWork` | `src/domain/live/eventSuccess/operations/liveWorkTriggers.ts` | Every minute: bounded recovery of saved roster, source, operational-notice, guest, delivery and checkpoint work; dormant pending operating-budget approval |
| `recoverSupplyIntakeRequests` | `src/domain/supply/supplyIntake/triggers.ts` | Hourly: picks up queued intake requests whose event was lost and requests whose worker stopped mid-lease |
| `refreshInstagramAccessToken` | `src/domain/organizers/instagramAccessTokenRefresh.ts` | Daily at 05:30 IST: with 30 days or less left, renews the Instagram Login token `instagramClaimWebhook` uses and records the new `CATCH_INSTAGRAM_ACCESS_TOKEN` version in `instagramAccessTokens`; does nothing where no Instagram account is set |
| `cleanUpStagedHostPhotosDaily` | `src/domain/events/eventHostPhotoStagingCleanup.ts` | Daily: deletes staged host photo originals (still carrying EXIF) older than 24 hours. |
| `expireEventWaitlistOffers` | `src/domain/bookings/waitlistOffers.ts` | Every 5 minutes: ends waitlist offers past their deadline and warns guests whose offer is about to end. |
| `remindTryItDrafts` | `src/surfaces/website/commands/tryItDraftsWhatsapp.ts` | Daily: one WhatsApp reminder, one to three days before a host's try-it drafts are deleted, if they had asked for the link. Off until its switch is on. |
| `expireTryItWorkspaces` | `src/surfaces/website/commands/workspaceExpiry.ts` | Daily: removes try-it workspaces unused for 30 days, unless kept, and export files a day old. |
| `reconcileFoundingHostPlacesDaily` | `src/domain/payments/foundingHosts/foundingHostTriggers.ts` | Daily 04:25 India time: takes the founding places the trigger missed for organizers that gained an owner in the last three days, still one per owner per city. |
| `rollupOrganizerInsightsDaily` | `src/domain/insights/organizerInsights/insightsRollup.ts` | Nightly organizerInsights roll-up per organiser-day from the host analytics marts and organizerFollows. |

### Storage-triggered

| Function | File | Trigger |
|----------|------|---------|
| `generateProfilePhotoThumbnail` | `src/domain/profiles/` | Profile photo finalize — creates avatar thumbnails |
| `generateOrganizerLogoThumbnail` | `src/domain/organizers/` | Organizer logo finalize — creates canonical organizer thumbnails |
| `generateOrganizerMediaThumbnails`, `generateEventMediaThumbnails` | `src/platform/media/` | Attached organizer and event media writes — creates and safely attaches responsive thumbnails |
| `moderatePhotoOnUpload` | `src/domain/safety/moderation/` | `onObjectFinalized` — SafeSearch analysis |

### HTTP

| Function | File | Purpose |
|----------|------|---------|
| `joinWaitlist` | `src/domain/sales/waitlist/` | Public marketing waitlist endpoint |
| `onHostPilotCheckIn` | `src/domain/supply/acquisition/` | Canonical roster check-in creates one private organiser activation after staff real-event review; no vendor export |
| `onOrganizerGrowthOrganizerWritten`, `onOrganizerGrowthClaimRequestCreated`, `onOrganizerGrowthParticipationWritten`, `onOrganizerGrowthGuestPaymentWritten`, `onOrganizerGrowthBookingPaymentWritten` | `src/domain/payments/growth/` | Record each organizer's dated steps (listed, claim asked, claimed, first event, first paid booking) in `organizerGrowthFacts`, keeping the earliest time, and stream them with paid bookings and refunds to BigQuery `organizer_growth_events` |
| `reconcileOrganizerGrowthDaily` | `src/domain/payments/growth/` | Nightly (03:40 India time): recomputes every organizer's growth steps from organizers, claim requests, booked events and captured checkouts and records any the triggers missed (the triggers are not retried); creates BigQuery `organizer_growth_events` if it is missing and sends only the rows it lacks, including form payments |
| `onAdConversionGrowthFactsWritten`, `sendAdConversions` | `src/domain/supply/acquisition/adConversions/` | Host-programme ad conversions (docs/ads_conversion_spec.md): new owned organizers and first booked events from `organizerGrowthFacts` are queued in `adConversionDeliveries` (hashed matching keys only) and sent every five minutes to Meta Conversions API and Google Data Manager. `AD_CONVERSIONS_MODE` defaults to off; `validate` sends test and validate-only requests |
| `metaLeadgenWebhook`, `onMetaLeadgenEventCreated` | `src/domain/supply/acquisition/metaLeadgen/` | Meta host lead forms: verified Facebook/Instagram `leadgen` webhooks are filed in `metaLeadgenEvents` (one per lead ID), then each lead is fetched with the CatchAds token and filed as a `meta_lead_ad` sales intent for review. Closed (503) until `META_LEADGEN_CREDENTIAL_VERSION` pins its webhook secret; only listed page IDs are taken |
| `adminManageAdMatchingOptOut` | `src/domain/supply/acquisition/adMatching/` | Support, safety, ops and the owner check, record or remove an ad-matching opt-out for a phone number and/or email (Admin Support). Each identifier is stored in `adMatchingOptOuts` only as a domain-separated hash of the digest the ad platforms receive; the response names kinds, never values. Recording cancels matching pending ad conversions at once; removal keeps who removed it. Audited |
| `syncMetaHostAudience` | `src/domain/supply/acquisition/adAudiences/` | Daily (04:20 India time) host customer list: the owners of real organizers with a first booked event, minus opted-out, deleted, staff, test, restricted and under-18 accounts, uploaded to the Meta custom audience "Catch \| Active hosts" as hashed email and phone with Meta's replace flow, so removals leave Meta within a day. Keeps a counts-only receipt in `adAudienceRuns`. `AD_AUDIENCES_MODE` defaults to off; Google Customer Match is not built |
| `adminManageOrganizerBills`, `generateOrganizerCycleBillsDaily` | `src/domain/payments/money/` | Bills per organizer from bookings paid into their own account, per rolling cycle (#1126): `commission.cycleDays` days anchored at trial end, billed in arrears once a day after each cycle closes (`organizerBillingCycles` pointer, at most once per cycle), cap per cycle, tools-only OR ticketing per cycle, commission on each payment's frozen terms, GST only when registered. Calendar-month bills made before the move stay readable and actionable; cycles never count a payment before the organizer's last month bill or 1 Nov 2026 IST. Send (per-financial-year invoice number, due date, Razorpay payment link), remind, mark paid (credits the nominator), write off. A host's first two sent cycle bills are staff-reviewed; later cycle bills are sent automatically by the daily run a day after they are made unless held (`hold`/`releaseHold` per bill, `holdOrganizer`/`releaseOrganizerHold` per organizer). Refunds recorded after a cycle bill was sent or paid are credited on the next cycle bill (`refundCredit`, `billRefundCredits.ts`) |
| `adminManageMoneySettings` | `src/domain/payments/money/` | Owner reads or replaces Catch's money settings (GST registered, bill due day, nominator credit rule) |
| `adminManageNominatorCredits` | `src/domain/payments/money/` | Nominator credit ledger: list, approve a nominator's owed credit at or above the minimum payout, record it paid |
| `adminManagePlatformCosts` | `src/domain/payments/money/` | A month's costs: hand-entered AI, Cloud, SMS and invoice totals, with recorded WhatsApp message charges (or an estimate from reserved dispatch costs for a month with none) until an invoice total is entered; Meta and Google Ads spend arrive as read-only `ads_meta` and `ads_google` rows from `importAdSpendDaily` |
| `importAdSpendDaily` | `src/domain/payments/money/` | Daily (05:30 India time) ad spend import: the month so far of Meta ad account insights (Graph v26.0, the pinned CatchAds token in `AD_CONVERSIONS_META_TOKEN_VERSION`) and Google Ads campaign `cost_micros` by date (`googleAds:search` v24, acting as the keyless ads service account in `AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT`), summed per campaign in paise and written as the month's `platformCosts` `ads_meta` (`meta_api`) and `ads_google` (`google_ads_api`) rows, replacing a hand-entered total. Each platform month imports at most once per India-time day; the month before is read again through the 3rd and once if never imported; an account not billing in INR is refused. A failing platform is logged by a short code (never a token or response body) and the other still imports. `AD_SPEND_IMPORT_MODE` defaults to off |
| `adminExportMoneyLedger` | `src/domain/payments/money/` | A month's ledger as CSV for Zoho Books: invoices issued, bill payments received, nominator credit paid, costs |
| `adminGetFinanceMonth` | `src/domain/payments/money/` | One month of Finance from bills, costs and nominator credit paid: ticket sales, what Catch earned (caps, free months, own terms), costs, Razorpay fees and GST that are not Catch's money, six-month series |
| `adminManagePaymentIssues` | `src/surfaces/admin/money/` | Money issues: captured website/offer payments not admitted after 15 minutes, refunds pending a day, payments needing review, failed native bookings and refunds, membership payments that were not applied, not refunded or need review, overdue bills; confirm booking re-checks the checkout with Razorpay now; close records it was handled |
| `adminGetGrowth` | `src/surfaces/admin/growth/` | Growth for a range from growth facts, bills, nominator credit and ad spend: cohorts by listing month, channels, nominators, best organizers |
| `getWalkthroughSlots` | `src/domain/sales/walkthroughs/publicCallables.ts` | Public (App Check): open walkthrough slots of the next days from the one staff calendar, India time, times only |
| `bookWalkthrough` | `src/domain/sales/walkthroughs/publicCallables.ts` | A prospective host books one slot with their code-verified WhatsApp number: transactional on the slot hold, idempotent per request id, rate limited; opens an Admin Inbox task, staff confirm on WhatsApp |
| `manageWalkthroughBooking` | `src/domain/sales/walkthroughs/publicCallables.ts` | Read, cancel or move a walkthrough booking with its manage token or its verified phone |
| `adminSetWalkthroughAvailability`, `adminListWalkthroughBookings`, `adminUpdateWalkthroughBooking` | `src/domain/sales/walkthroughs/adminCallables.ts` | Admin and owner set the walkthrough staff calendar (weekly India-time windows, slot length, lead time, closed dates), list bookings with each verified number, and confirm or cancel one |
| `submitListingRequest` | `src/domain/supply/takedownRequests/intake.ts` | Public HTTP (App Check, hashed network and email limits): one structured listing request from `/listings/request/`, idempotent per requester email and client request id; records deadlines, sends nothing |
| `adminGetTakedownRequest`, `adminUpdateTakedownRequest` | `src/surfaces/admin/takedownRequests/admin.ts` | Admin, owner and support open a listing request and take its fixed steps; admins and the owner decide and can suspend the named organiser's page in one step (`suspendOrganizer`); one appeal decided by someone else |
| `adminListNotifySignups`, `adminManageNotifySignups` | `src/domain/sales/notifySignups/` | Who asked on the website to be messaged, by city and by what they asked for; an audited export of their numbers; and the owner's approval of a one-time "we're open in your city" WhatsApp message |
| `adminGetCityInterest` | `src/domain/sales/cityInterest/` | Interest by city from the `cityInterest` counters: people per city in all and over the last 7 and 30 days against the days before |
| `adminGetHostSources` | `src/surfaces/admin/hostSources/` | Where hosts come from: people who got in touch, by page and campaign, with sign-ups and paying hosts |
| `adminListStoppedDrafts` | `src/surfaces/admin/stoppedDrafts/` | Try-it drafts hosts started and left, and whether anyone may message them |
| `adminListTestRecords`, `adminMarkTestRecord` | `src/surfaces/admin/testRecords/` | Records marked as tests, which Admin counts and lists leave out, and a dry-run list of likely ones |
| `adminGetMarketplace` | `src/domain/insights/marketplace/` | Marketplace from the warehouse's raw Firestore export views: events a week, places filled, no-shows and waitlists by city; guests by first-booking month and whether they came back; bookings each week; organizers going quiet with their sales owner |
| `ingestEventRosterWebhook` | `src/domain/bookings/eventRosterHandoffs.ts` | Receive one HMAC-verified, provider-authenticated roster attachment through a capability-bound email or WhatsApp handoff |
| `organizerWhatsappWebhook` | `src/domain/messaging/organizerWhatsappWebhook.ts` | Verify Meta webhook signatures and project delivery or STOP events without retaining message content |
| `agentDoor` | `src/surfaces/website/commands/agentDoor/http.ts` | The organizer agent door: through the website's Hosting rewrites, the MCP endpoint (`/mcp`) and OAuth server (`/oauth/*`, `/.well-known/*`) on the shared agent-door code in `src/platform/agentAccess/`. Its tools are the catalog commands that list the agent surface, run through their own handlers as the member who connected the agent (`src/surfaces/website/commands/agentDoor/README.md`). |
| `razorpayWebhook` | `src/domain/payments/razorpayWebhook.ts` | Verifies Razorpay's signature and settles organizers' bills (`payment_link.paid`, `invoice.paid`). Other events are acknowledged and ignored. |
| `stripeWebhook` | `src/entries/payments/wiring/stripeWebhook.ts` | Verifies Stripe's signature and settles the guest payment or booking the event names. |
<!-- fn-inventory:end -->

## Shared modules

| Module | Purpose |
|--------|---------|
| `src/platform/callables/callableOptions.ts` | App Check enforcement policy |
| `src/platform/generated/` | Contract-generated JSON Schema types, Admin SDK Firestore types, and Ajv validators |
| `src/platform/callables/rateLimit.ts` | Per-user Firestore-transaction rate limiter + IP limiter |
| `src/platform/access/auth.ts` | `requireAuth()` helper (extracts uid from callable request) |
| `src/platform/callables/validation.ts` | `validateCallableWithAjv()` — generated Ajv request body validation |
| `src/platform/records/dates.ts` | `computeAge()` — shared DOB → age helper |
| `src/platform/operations/` | Portable operation models, validation, reducers, repositories, and server-only persistence ports |
| `scripts/operations/import-shadow-projection.cjs` | Dry-run-first, alias-bound and production-guarded import/repair of a canonical Supply Intake shadow export into server-only run/work-item collections |
| `src/domain/safety/moderation/textFilter.ts` | `moderateText()` — block/flag word list checker |

## Rate limiting

All callable functions that accept user input are rate-limited via
`checkRateLimit()` from `src/platform/callables/rateLimit.ts`. Each callable passes its
own `{maxRequests, windowMs}` limit where it calls `checkRateLimit()`; the
limit is required. Never add per-action limits to `rateLimit.ts`: nearly
every Function imports it, so editing it redeploys them all. Its frozen
`LEGACY_RATE_LIMITS` table may only shrink. Limits are enforced via
Firestore transactions.
Counter documents are written to `rateLimits/{uid}_{action}_{windowKey}`.
A TTL policy on `expiresAt` auto-deletes counters after their window expires.

A small read uses `checkInstanceRateLimit()` from
`src/platform/callables/instanceRateLimit.ts` instead. It counts in the instance's memory,
so it adds no database call, but each running instance counts on its own.
Use it for a read of a few known documents that shows only the caller's own
state or one organizer's settings, such as `getEventChatAccess`. Keep `checkRateLimit()` for writes and for any
read that returns other people's data, scans a list, or does work that costs
money, because its count holds across instances. It also runs before the read,
so an over-limit caller stops before any billed work; do not start it alongside
the read.

The `joinWaitlist` HTTP endpoint uses `checkIpRateLimit()` — an in-memory
per-IP counter (3 POSTs per hour). This does not survive cold starts. Its
website leads (`requestKind`) also use `checkRateLimit()`, with
`joinWaitlistLeadNetwork` (per hashed network address) and
`joinWaitlistLeadNumber` (per hashed number).

## Content moderation

**Photos:** `moderatePhotoOnUpload` events Google Cloud Vision SafeSearch on
every Storage upload. Images with `VERY_LIKELY` adult/violent content are
deleted and removed from the user's grouped `profilePhotos`. `LIKELY`
content is flagged for human review. Requires Cloud Vision API enabled on the
GCP project.

**Text:** `moderateChatMessage` checks every chat message against a block-list
(hate speech, slurs, explicit content, self-harm) and a flag-list (profanity,
solicitation, drug references). Blocked messages are replaced with
`[message removed for review]`. Flagged messages are left intact and written
to `moderationFlags/{id}`.

Both moderation systems write to the `moderationFlags` collection (server-only,
no client read/write). See `firestore.rules` for the collection rules.

## Security Defaults

Callable app endpoints must use the shared App Check options from
`src/platform/callables/callableOptions.ts`.

Use:

```ts
onCall(appCheckCallableOptions, handler)
onCall(appCheckCallableOptionsWithSecrets([...]), handler)
```

Do not inline `{enforceAppCheck: true, invoker: "public"}` in individual
function files. Firebase callable Gen 2 functions must be publicly invokable at
the Cloud Event/IAM layer so client SDK calls can reach the callable adapter; App
Check and Firebase Auth are then enforced by the shared callable options and
each handler. The shared options declare this intent, and the default `npm test`
suite includes a guard test that fails when an exported callable does not use
the shared App Check options.

The isolated `demo-catch` emulator suite omits App Check only when the
Functions emulator flag and all three dependent loopback emulator addresses
match. Deployed dev and production callables still enforce App Check.

`tool/deploy_firebase_targets.sh` synchronizes callable invokers immediately
after each successful Functions phase. The sync command discovers live Cloud
Functions v2 endpoints labeled `deployment-callable=true`, follows pagination,
and uses each exact `serviceConfig.service`; this preserves intentionally live
legacy callables without maintaining a second source list. It grants `allUsers`
only `roles/run.invoker` on those Cloud Run services and preserves existing IAM
bindings. Firebase Auth and App Check remain enforced by the callable adapter
and handler. For controlled recovery, run
`npm run sync:callable-invokers -- <project-id> [...]` directly.

The public `joinWaitlist` endpoint is an HTTPS endpoint for the marketing site,
not a Firebase callable function. It uses an explicit CORS origin allowlist for
Catch domains, Firebase Hosting domains, and local previews. Keep any future
public web-abuse controls for that endpoint separate from callable App Check
enforcement. Its website leads verify the `X-Firebase-AppCheck` header in the
handler, exempt only where `enforceAppCheckForRuntime` exempts callables.

## Backend rules

No tool checks these. Hold new Functions code to them in review.

- **Idempotent triggers:** every `onDocument*` or `onObject*` trigger and payment
  webhook guards non-idempotent side effects (push, auto-id flag writes, counter
  increments) with a deterministic `functionEventReceipts` receipt from
  `src/platform/records/eventReceipts.ts`. Writes whose id is already deterministic need no
  guard.
- **Payments:** each provider has a signature-verified webhook and a scheduled
  reconciliation sweep, and a pending payment document is written at order creation,
  keyed by order id. A failed refund ends in a distinct status (`reviewRequired`)
  with a structured alert, never silently as complete.
- **Client ids and paths:** identifiers and storage paths from a client are
  validated for ownership and format before use as document ids, canonical URLs or
  slugs, or admin-SDK action targets. A profile photo `storagePath`, for example,
  must sit under `users/{uid}/`. A client id is never trusted as a deletion target
  or public path.
- **Moderation boundary:** moderation runs at the write boundary, so the stored
  document, the denormalized `lastMessagePreview` and every delivery channel never
  carry blocked content. Publicly rendered free text (reviews, reviewer names, host
  responses) is moderated too.
- **Aggregation triggers:** return early when the relevant fields did not change,
  and bound queries with `count()`, limits or incremental deltas rather than scanning
  a whole collection or lifetime history on every write.
- **Free text and leaks:** user free text (reviews, occupation, company, names) is
  length-bounded on the server. Logs and client errors never carry PII or a raw
  upstream error body such as a Google Places `error.message`.
- **One source of logic:** authorization, eligibility, attendance and state-machine
  logic lives in one shared module, not copies in sibling features.

See [Write Path Discipline](../docs/data_contracts.md#write-path-discipline) for
partial writes and denormalized fields.

## Request validation

Callable functions that accept structured user input should use the generated
Ajv validator module for their payload with
`validateCallableWithAjv(request, validator)` from `src/platform/callables/validation.ts`.
A contract gets runtime modules only when its spec name is listed in
`contracts/functions/runtime_modules.json`; add it there and regenerate.

```ts
import {CreateEventCallablePayload} from "../../platform/generated/createEventCallablePayload";
import {validateCreateEventCallablePayload} from "../../platform/generated/validators/createEventInput";
import {validateCallableWithAjv} from "../../platform/validation";

const data = validateCallableWithAjv<CreateEventCallablePayload>(
  request,
  validateCreateEventCallablePayload,
  normalizeCreateEventPayload,
);
```

Contract sources live under `contracts/`. Regenerate TypeScript validators,
serialized document types, and Admin SDK Timestamp document types with
`node tool/contracts/generate_schema_contracts.mjs`; `./tool/check_data_contract.sh`
fails if generated output is stale. Normalization stays explicit at the callable
boundary so JSON Schema validation remains side-effect free.

Use `src/platform/generated/firestoreAdminTypes.ts` for Admin SDK reads/writes
that return live `FirebaseFirestore.Timestamp` instances. Do not add validation
logic or canonical field definitions there; add or edit the relevant schema in
`contracts/` first.

## Runtime configuration

`EVENT_SUCCESS_DRAFT_PREPARATION_ATTEMPTS` controls the bounded attempts used by
the asynchronous next-rotation draft trigger. It accepts an integer from 1 to
10 and defaults to 3 when absent or invalid. This configuration affects retry
resilience only; rotation publication never performs synchronous generation.

The compiled entry point loads each Function's module the first time its
export is read. Every Function runs as its own Cloud Run service that reads
only its own export, so a cold start loads that Function's code instead of
the whole backend. `scripts/lazy-entry.cjs` writes `lib/index.js` after `tsc`
(the `postbuild` step) from the compiled setup and one lazy getter per
exported Function, requiring its defining module directly, and fails the
build on any entry shape `scripts/functionExports.cjs` rejects. Global
options still run before any Function is defined. Deploy discovery and the
emulator read every export, so they load everything as before.

## Secrets

Razorpay secret definitions live in `src/domain/payments/razorpay.ts`.

Current state (since 2026-11-20): `prod` uses Catch's live Razorpay key and
`dev` uses Catch's test-mode key, both from Catch's own Razorpay account. Each
project holds its own plain `RAZORPAY_PUBLIC_KEY_ID` parameter and server-only
`RAZORPAY_KEY_SECRET` secret, and `razorpayWebhook` verifies deliveries with
that project's `RAZORPAY_WEBHOOK_SECRET`. Rotating a key means storing the new
secret version, updating the parameter, and redeploying the Functions that
mount the secret (`docs/release_operations.md`).

## External API dependencies

| API | Purpose | How to enable |
|-----|---------|---------------|
| Google Cloud Vision | SafeSearch photo moderation | `gcloud services enable vision.googleapis.com --project=<id>` |
| Razorpay | Payment processing | API keys in Firebase Secret Manager |

Without Cloud Vision enabled, `moderatePhotoOnUpload` fails silently on cold
start — photos are allowed but never scanned.

## Deploy runbook

For multi-surface deploys (functions + rules + storage), follow
[`docs/release_operations.md`](../docs/release_operations.md). The runbook
covers ordering dependencies (`config/cities` before rules), smoke tests, and
release evidence.

## Firestore rules

`firebase.json` includes a predeploy hook that runs Functions tests and the
Firestore rules emulator suite before every
`firebase deploy --only firestore:rules`. Broken rules fail the deploy before
reaching Firebase. The same rules tests run in CI on every PR that touches
`firestore.rules` or the schema/contract files
(`.github/workflows/firestore-rules-ci.yml`).

Firestore rules tests live in `test/rules/`, one `<collection>.rules.test.cjs`
file per collection area with shared fixtures and the emulator lifecycle in
`test/rules/rulesHarness.cjs`; Storage rules tests live at
`test/storage.rules.test.cjs`. They use the `@firebase/rules-unit-testing`
emulators. The `.rules.test.cjs` suffix puts a new rules file in the strict list.
Each collection's file in `tool/contracts/firestore_contract/collections/` names its rules
test as `rulesTestFile`, or is listed in `collectionsWithoutRulesTests` (in
`tool/contracts/firestore_contract/contract.json`) with a
reason; `tool/contracts/check_firestore_contract.mjs` enforces one or the other. Add test cases for any new rule conditions, especially `diff()`
checks, `hasOnly`/`hasAll` shape validation, and Storage paths that depend on
Firestore relationship documents.

Run the rules suite through the Firestore + Storage emulator wrapper unless you
already have Firestore on `127.0.0.1:8080` and Storage on `127.0.0.1:9199`.
A direct `npm run test:rules` from this directory only works when those
emulators are already running; `connect ECONNREFUSED` means the emulator
workflow is missing, not necessarily that the rules changed incorrectly.

`test:rules` runs the strict list that `scripts/run-tests.cjs` derives from
file names: `src/**/*.emulator.test.ts`, `test/**/*.emulator.test.cjs` and
`test/**/*.rules.test.cjs`. Name a new emulator-dependent test that way; there
is no list to edit, and `scripts/run-tests.test.cjs` fails when an
emulator-guarded test is named otherwise.

## Commands

Start local development without deploying Functions or using live Firebase:

```bash
npm --prefix functions ci
npm --prefix functions run serve
# In another terminal, from the repository root:
./tool/flutter_with_env.sh local --role host run -d chrome
./tool/flutter_with_env.sh local run -d chrome
```

`serve` builds Functions and starts Auth, Functions, Firestore, and Storage
on the explicit `demo-catch` project. `start` is the same command. The wrapper
uses temporary built code, the checked-in rules, and placeholder secrets from
the existing environment-readiness inventory. It does not copy local secret
files or reuse Google Application Default Credentials. External payments,
messaging, search, and Google API integrations therefore need mocks or explicit
live-dev testing. This is Firebase isolation, not a network sandbox.

The Emulator UI is at `http://127.0.0.1:4000`. Local state is discarded when
the suite stops; no cloud resources are created. Restart `serve` after changing
Functions source. For a bounded local check, use
`npm --prefix functions run serve -- --exec '<local test command>'`.
The Flutter local target supports web and tests; native device and external
integration checks continue to use the explicit `dev` target. See
[`firebase/README.md`](../firebase/README.md) for environment selection.

`npm --prefix functions test` builds TypeScript, then recursively discovers
compiled `lib/**/*.test.js` and non-rules harness specs under
`test/**/*.test.cjs` and `scripts/**/*.test.cjs`. New domain folders do not require a hand-maintained test
script. Firestore and Storage rules stay in the emulator-owned lane below.

```bash
npm --prefix functions run lint
npm --prefix functions test
firebase emulators:exec --project demo-catch-rules --only firestore,storage "npm --prefix functions run test:rules"
./tool/firebase_with_env.sh dev deploy --only functions
./tool/firebase_with_env.sh prod deploy --only functions
./tool/firebase_with_env.sh dev deploy --only firestore:rules
./tool/firebase_with_env.sh prod deploy --only firestore:rules
npm run sync:callable-invokers -- catchdates-dev catch-dating-app-64e51
```

| `updateOrganizerEventSetupDefaults` | Revision-fenced manager save of private suggestions; no provider activation. |
