#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import {createRequire} from "node:module";
import {fileURLToPath} from "node:url";
import * as schemaRegistry from "./generated/schema_contract_registry.mjs";

const toolDir = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(toolDir, "../..");
const requireFromRepo = createRequire(
  new URL("../../functions/package.json", import.meta.url),
);

const Ajv = requireFromRepo("ajv");
const addFormats = requireFromRepo("ajv-formats");

export const fixtureSchemaCases = Object.freeze([
  ["valid/host_contact_summary.json", "hostContactSummaryDocumentSchema"],
  ["valid/host_directory_summary.json", "hostDirectorySummaryDocumentSchema"],
  ["valid/organizer_setup_preferences_sparse.json", "organizerEventSetupPreferencesSchema"],
  ["invalid/event_success_feedback_doc_rating_too_high.json", "eventSuccessFeedbackDocumentSchema"],
  ["invalid/organizer_setup_preferences_null.json", "organizerEventSetupPreferencesSchema"],
  ["invalid/organizer_setup_preferences_secret.json", "organizerEventSetupPreferencesSchema"],
  ["invalid/organizer_setup_preferences_unattested.json", "organizerEventSetupPreferencesSchema"],
  ["valid/update_organizer_setup_defaults_clear.json", "updateOrganizerEventSetupDefaultsCallablePayloadSchema"],
  ["invalid/update_organizer_setup_defaults_clear_value.json", "updateOrganizerEventSetupDefaultsCallablePayloadSchema"],
  ["valid/update_organizer_setup_defaults_board.json", "updateOrganizerEventSetupDefaultsCallablePayloadSchema"],
  ["invalid/update_organizer_setup_defaults_bad_refund.json", "updateOrganizerEventSetupDefaultsCallablePayloadSchema"],
  ["valid/organizer_setup_preferences_board.json", "organizerEventSetupPreferencesSchema"],
  ["valid/event_doc_link_listing.json", "eventDocumentSchema"],
  ["valid/set_event_publication_settings.json", "setEventPublicationCallablePayloadSchema"],
  ["invalid/set_event_publication_bad_listing.json", "setEventPublicationCallablePayloadSchema"],
  ["valid/update_private_event_preferences_optional_intents.json", "updatePrivateEventPreferencesCallablePayloadSchema"],
  ["valid/update_private_event_details_plan_visibility.json", "updatePrivateEventDetailsCallablePayloadSchema"],
  ["valid/update_private_event_details_external_booking.json", "updatePrivateEventDetailsCallablePayloadSchema"],
  ["invalid/update_private_event_details_external_booking_http.json", "updatePrivateEventDetailsCallablePayloadSchema"],
  ["valid/create_private_event_series_payload.json", "createPrivateEventSeriesCallablePayloadSchema"],
  ["invalid/create_private_event_series_payload_too_many.json", "createPrivateEventSeriesCallablePayloadSchema"],
  ["valid/grant_booking_messages_permission_payload.json", "grantBookingMessagesPermissionCallablePayloadSchema"],
  ["valid/publish_event_series_payload.json", "publishEventSeriesCallablePayloadSchema"],
  ["invalid/grant_booking_messages_permission_payload_unknown_terms.json", "grantBookingMessagesPermissionCallablePayloadSchema"],
  ["invalid/publish_event_series_payload_no_dates.json", "publishEventSeriesCallablePayloadSchema"],
  ["valid/host_event_setup_view_facts.json", "hostEventSetupViewDocumentSchema"],
  ["valid/listing_suppression_doc.json", "listingSuppressionDocumentSchema"],
  ["valid/listing_suppression_doc_flagged.json", "listingSuppressionDocumentSchema"],
  ["invalid/listing_suppression_doc_clear_identity.json", "listingSuppressionDocumentSchema"],
  ["invalid/listing_suppression_doc_named_case.json", "listingSuppressionDocumentSchema"],
  ["invalid/listing_suppression_doc_extra_name.json", "listingSuppressionDocumentSchema"],

  ["valid/activity_notification_doc.json", "activityNotificationDocumentSchema"],
  ["valid/host_membership_doc.json", "hostMembershipDocumentSchema"],
  ["valid/host_membership_plan_doc.json", "hostMembershipPlanDocumentSchema"],
  ["valid/event_membership_rules_doc.json", "eventMembershipRulesDocumentSchema"],
  ["valid/manage_host_membership_plans_save_payload.json", "manageHostMembershipPlansCallablePayloadSchema"],
  ["invalid/host_membership_doc_unknown_status.json", "hostMembershipDocumentSchema"],
  ["invalid/host_membership_plan_doc_extra_terms_key.json", "hostMembershipPlanDocumentSchema"],
  ["invalid/manage_host_membership_plans_payload_over_mandate_limit.json", "manageHostMembershipPlansCallablePayloadSchema"],
  ["valid/activity_preferences.json", "activityPreferencesSchema"],
  ["valid/block_doc.json", "blockDocumentSchema"],
  ["valid/block_user_payload.json", "blockUserCallablePayloadSchema"],
  ["valid/cancel_event_payload.json", "cancelEventCallablePayloadSchema"],
  ["valid/chat_message_doc.json", "chatMessageDocumentSchema"],
  ["valid/organizer_doc.json", "organizerDocumentSchema"],
  ["valid/organizer_doc_listing_program.json", "organizerDocumentSchema"],
  ["invalid/organizer_doc_listing_program_extra_field.json", "organizerDocumentSchema"],
  ["valid/listing_program_settings_doc.json", "listingProgramSettingsDocumentSchema"],
  ["valid/admin_approve_organizer_listing_programmatic_payload.json", "adminApproveOrganizerListingCallablePayloadSchema"],
  ["invalid/admin_approve_organizer_listing_nightlife_payload.json", "adminApproveOrganizerListingCallablePayloadSchema"],
  ["valid/organizer_follow_doc.json", "organizerFollowDocumentSchema"],
  ["valid/organizer_post_doc.json", "organizerPostDocumentSchema"],
  ["valid/get_follower_update_allowance_payload.json", "getFollowerUpdateAllowanceCallablePayloadSchema"],
  ["invalid/get_follower_update_allowance_payload_no_organizer.json", "getFollowerUpdateAllowanceCallablePayloadSchema"],
  ["valid/config_cities_doc.json", "configCitiesDocumentSchema"],
  ["invalid/config_cities_doc_unknown_lifecycle.json", "configCitiesDocumentSchema"],
  ["valid/config_brand_doc.json", "configBrandDocumentSchema"],
  ["valid/public_founding_host_offer_doc.json", "publicFoundingHostOfferDocumentSchema"],
  ["invalid/public_founding_host_offer_doc_organizer_identity.json", "publicFoundingHostOfferDocumentSchema"],
  ["valid/founding_host_place_doc.json", "foundingHostPlaceDocumentSchema"],
  ["valid/organizer_referral_doc.json", "organizerReferralDocumentSchema"],
  ["invalid/organizer_referral_doc_cash_reward.json", "organizerReferralDocumentSchema"],
  ["valid/organizer_bill_referral_reward_doc.json", "organizerBillDocumentSchema"],
  ["valid/founding_host_owner_place_doc.json", "foundingHostOwnerPlaceDocumentSchema"],
  ["invalid/founding_host_owner_place_doc_organizer_missing.json", "foundingHostOwnerPlaceDocumentSchema"],
  ["valid/admin_manage_founding_host_offers_replace_payload.json", "adminManageFoundingHostOffersCallablePayloadSchema"],
  ["invalid/admin_manage_founding_host_offers_cap_over_limit.json", "adminManageFoundingHostOffersCallablePayloadSchema"],
  ["valid/create_chat_message_client_write.json", "createChatMessageClientWriteSchema"],
  ["valid/create_organizer_payload.json", "createOrganizerCallablePayloadSchema"],
  ["valid/create_organizer_response.json", "createOrganizerCallableResponseSchema"],
  ["valid/create_event_invite_link_payload.json", "createEventInviteLinkCallablePayloadSchema"],
  ["valid/create_event_payload.json", "createEventCallablePayloadSchema"],
  ["valid/create_event_review_payload.json", "createEventReviewCallablePayloadSchema"],
  ["valid/create_event_waitlist_offers_payload.json", "createEventWaitlistOffersCallablePayloadSchema"],
  ["valid/create_profile_decision_client_write.json", "createProfileDecisionClientWriteSchema"],
  ["valid/create_saved_event_client_write.json", "createSavedEventClientWriteSchema"],
  ["valid/delete_event_payload.json", "deleteEventCallablePayloadSchema"],
  ["valid/delete_event_review_payload.json", "deleteEventReviewCallablePayloadSchema"],
  ["valid/delete_saved_event_client_write.json", "deleteSavedEventClientWriteSchema"],
  ["valid/deleted_user_tombstone_doc.json", "deletedUserTombstoneDocumentSchema"],
  ["valid/disable_event_invite_link_payload.json", "disableEventInviteLinkCallablePayloadSchema"],
  ["valid/event_doc.json", "eventDocumentSchema"],
  ["valid/event_program_doc.json", "eventDocumentSchema"],
  ["valid/event_broadcast_doc.json", "eventBroadcastDocumentSchema"],
  ["valid/event_attendee_doc.json", "eventAttendeeDocumentSchema"],
  ["valid/event_attendee_doc_party_size.json", "eventAttendeeDocumentSchema"],
  ["valid/event_attendee_booking_doc.json", "eventAttendeeDocumentSchema"],
  ["valid/push_installation_doc.json", "pushInstallationDocumentSchema"],
  ["valid/event_staff_presence_doc.json", "eventStaffPresenceDocumentSchema"],
  ["invalid/event_staff_presence_doc_invalid_role.json", "eventStaffPresenceDocumentSchema"],
  ["valid/event_id_payload.json", "eventIdCallablePayloadSchema"],
  ["valid/event_invite_link_doc.json", "eventInviteLinkDocumentSchema"],
  ["valid/event_live_position_doc.json", "eventLivePositionDocumentSchema"],
  ["valid/event_participation_doc.json", "eventBookingDocumentSchema"],
  ["valid/event_private_access_doc.json", "eventPrivateAccessDocumentSchema"],
  ["valid/event_safety_report_doc.json", "eventSafetyReportDocumentSchema"],
  ["valid/event_success_assignment_doc.json", "eventSuccessAssignmentDocumentSchema"],
  ["valid/event_success_compatibility_response_doc.json", "eventSuccessCompatibilityResponseDocumentSchema"],
  ["valid/event_success_conversation_graph_doc.json", "eventSuccessConversationGraphDocumentSchema"],
  ["valid/event_success_feedback_doc.json", "eventSuccessFeedbackDocumentSchema"],
  ["valid/event_success_feedback_doc_overall_only.json", "eventSuccessFeedbackDocumentSchema"],
  ["valid/event_success_late_arrival_doc.json", "eventSuccessLateArrivalDocumentSchema"],
  ["valid/event_success_plan_doc.json", "eventSuccessPlanDocumentSchema"],
  ["valid/event_success_plan_doc_run_settings.json", "eventSuccessPlanDocumentSchema"],
  ["valid/event_entry_doc.json", "eventEntryDocumentSchema"],
  ["valid/event_contest_match_doc.json", "eventContestDocumentSchema"],
  ["valid/event_contest_turn_doc.json", "eventContestDocumentSchema"],
  ["invalid/event_contest_doc_three_sides.json", "eventContestDocumentSchema"],
  ["valid/event_contest_mark_doc.json", "eventContestMarkDocumentSchema"],
  ["valid/save_event_plan_step_payload.json", "saveEventPlanStepCallablePayloadSchema"],
  ["invalid/save_event_plan_step_payload_bad_op.json", "saveEventPlanStepCallablePayloadSchema"],
  ["valid/event_success_live_action_pause.json", "eventSuccessLiveActionCallablePayloadSchema"],
  ["valid/set_event_close_out_payload.json", "setEventCloseOutCallablePayloadSchema"],
  ["invalid/set_event_close_out_payload_bad_time.json", "setEventCloseOutCallablePayloadSchema"],
  ["valid/change_event_crawl_stop_payload.json", "changeEventCrawlStopCallablePayloadSchema"],
  ["invalid/change_event_crawl_stop_payload_missing_stop.json", "changeEventCrawlStopCallablePayloadSchema"],
  ["valid/event_success_presence_doc.json", "eventSuccessPresenceDocumentSchema"],
  ["valid/event_success_preference_doc.json", "eventSuccessPreferenceDocumentSchema"],
  ["valid/event_success_scorecard_doc.json", "eventSuccessScorecardDocumentSchema"],
  ["valid/event_success_standings_doc.json", "eventSuccessStandingsDocumentSchema"],
  ["valid/event_success_unit_outcomes_doc.json", "eventSuccessUnitOutcomesDocumentSchema"],
  ["valid/event_success_wingman_request_doc.json", "eventSuccessWingmanRequestDocumentSchema"],
  ["valid/event_waitlist_offer_doc.json", "eventWaitlistOfferDocumentSchema"],
  ["valid/explore_search_response.json", "exploreSearchCallableResponseSchema"],
  ["valid/external_event_doc.json", "externalEventDocumentSchema"],
  ["valid/organizer_public_page_doc.json", "organizerPublicPageDocumentSchema"],
  ["valid/organizer_public_page_doc_custom_domain.json", "organizerPublicPageDocumentSchema"],
  ["invalid/organizer_public_page_doc_custom_domain_with_path.json", "organizerPublicPageDocumentSchema"],
  ["valid/custom_domain_organizer_page_active_doc.json", "customDomainDocumentSchema"],
  ["valid/custom_domain_form_pending_dns_doc.json", "customDomainDocumentSchema"],
  ["valid/custom_domain_suspended_doc.json", "customDomainDocumentSchema"],
  ["invalid/custom_domain_doc_punycode_host.json", "customDomainDocumentSchema"],
  ["invalid/custom_domain_doc_apex_host.json", "customDomainDocumentSchema"],
  ["invalid/custom_domain_doc_active_without_provider_hostname.json", "customDomainDocumentSchema"],
  ["invalid/custom_domain_doc_suspended_without_suspension.json", "customDomainDocumentSchema"],
  ["invalid/custom_domain_doc_active_held_for_review.json", "customDomainDocumentSchema"],
  ["invalid/custom_domain_doc_pending_without_lease.json", "customDomainDocumentSchema"],
  ["invalid/custom_domain_doc_history_over_limit.json", "customDomainDocumentSchema"],
  ["valid/request_organizer_domain_payload.json", "requestOrganizerDomainCallablePayloadSchema"],
  ["invalid/request_organizer_domain_payload_extra_target.json", "requestOrganizerDomainCallablePayloadSchema"],
  ["valid/get_organizer_domain_payload.json", "getOrganizerDomainCallablePayloadSchema"],
  ["valid/check_organizer_domain_payload.json", "checkOrganizerDomainCallablePayloadSchema"],
  ["invalid/check_organizer_domain_payload_unnormalized_host.json", "checkOrganizerDomainCallablePayloadSchema"],
  ["valid/remove_organizer_domain_payload.json", "removeOrganizerDomainCallablePayloadSchema"],
  ["invalid/remove_organizer_domain_payload_missing_generation.json", "removeOrganizerDomainCallablePayloadSchema"],
  ["valid/organizer_domain_response_pending.json", "organizerDomainCallableResponseSchema"],
  ["valid/organizer_domain_response_live.json", "organizerDomainCallableResponseSchema"],
  ["valid/organizer_domain_response_none.json", "organizerDomainCallableResponseSchema"],
  ["invalid/organizer_domain_response_provider_leak.json", "organizerDomainCallableResponseSchema"],
  ["valid/event_public_page_doc.json", "eventPublicPageDocumentSchema"],
  ["valid/event_public_page_doc_cancelled.json", "eventPublicPageDocumentSchema"],
  ["valid/public_page_build_doc.json", "publicPageBuildDocumentSchema"],
  ["valid/city_plans_doc.json", "cityPlansDocumentSchema"],
  ["valid/organizer_directory_doc.json", "organizerDirectoryDocumentSchema"],
  ["valid/listing_request_remove_and_do_not_list.json", "listingRequestHTTPRequestSchema"],
  ["valid/listing_request_trademark_unregistered.json", "listingRequestHTTPRequestSchema"],
  ["valid/takedown_request_doc.json", "takedownRequestDocumentSchema"],
  ["valid/fetch_event_success_wingman_candidates_response.json", "fetchEventSuccessWingmanCandidatesCallableResponseSchema"],
  ["valid/fetch_swipe_candidates_response.json", "fetchSwipeCandidatesCallableResponseSchema"],
  ["valid/command_receipt_doc.json", "commandReceiptDocumentSchema"],
  ["valid/host_profile_doc.json", "hostProfileDocumentSchema"],
  ["valid/join_waitlist_request_host.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/join_waitlist_request_member.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/join_waitlist_request_runner_compatibility.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/join_waitlist_request_whatsapp.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/join_waitlist_request_whatsapp_app_launch.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/join_waitlist_request_whatsapp_city_id.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/admin_get_city_interest_response.json", "adminGetCityInterestCallableResponseSchema"],
  ["valid/city_interest_doc.json", "cityInterestDocumentSchema"],
  ["valid/join_waitlist_request_whatsapp_city_other.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/join_waitlist_request_weddings.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/join_waitlist_request_weddings_started.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/join_waitlist_request_host_phone_only.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/join_waitlist_request_lead_app_link.json", "joinWaitlistHTTPRequestSchema"],
  ["invalid/join_waitlist_request_lead_app_link_guest.json", "joinWaitlistHTTPRequestSchema"],
  ["valid/host_response_summary_offered.json", "hostResponseSummaryDocumentSchema"],
  ["valid/admin_grant_organizer_entitlement_payload.json", "adminGrantOrganizerEntitlementCallablePayloadSchema"],
  ["valid/admin_revoke_organizer_entitlement_grant_payload.json", "adminRevokeOrganizerEntitlementGrantCallablePayloadSchema"],
  ["valid/get_organizer_entitlement_payload.json", "getOrganizerEntitlementCallablePayloadSchema"],
  ["valid/join_waitlist_response_error.json", "joinWaitlistHTTPResponseSchema"],
  ["valid/join_waitlist_response_success.json", "joinWaitlistHTTPResponseSchema"],
  ["valid/list_suvbot_demo_actions_response.json", "listSuvbotDemoActionsCallableResponseSchema"],
  ["valid/mark_event_attendance_payload.json", "markEventAttendanceCallablePayloadSchema"],
  ["valid/mark_event_attendance_response.json", "markEventAttendanceCallableResponseSchema"],
  ["valid/mark_notification_read_client_write.json", "markNotificationReadClientWriteSchema"],
  ["valid/match_doc.json", "matchDocumentSchema"],
  ["valid/moderation_flag_doc.json", "moderationFlagDocumentSchema"],
  ["valid/native_refund_recovery_cursor.json", "nativeRefundRecoveryCursorDocumentSchema"],
  ["valid/onboarding_draft_doc.json", "onboardingDraftDocumentSchema"],
  ["valid/organizer_attention_item_doc.json", "organizerAttentionItemDocumentSchema"],
  ["valid/organizer_campaign_recipient_program_doc.json", "organizerCampaignRecipientDocumentSchema"],
  ["valid/organizer_entitlement_doc.json", "organizerEntitlementsDocumentSchema"],
  ["valid/organizer_entitlement_mutation_response.json", "organizerEntitlementMutationCallableResponseSchema"],
  ["valid/organizer_entitlement_response.json", "organizerEntitlementCallableResponseSchema"],
  ["valid/organizer_program_doc.json", "organizerProgramDocumentSchema"],
  ["valid/payment_doc.json", "paymentDocumentSchema"],
  ["valid/attested_guest_payment.json", "attestedGuestPaymentDocumentSchema"],
  ["valid/attested_guest_payment_event_door.json", "attestedGuestPaymentDocumentSchema"],
  ["valid/attested_guest_payment_program_door.json", "attestedGuestPaymentDocumentSchema"],
  ["valid/record_event_door_payment_payload.json", "recordEventDoorPaymentCallablePayloadSchema"],
  ["valid/send_event_offer_payment_request_payload.json", "sendEventOfferPaymentRequestCallablePayloadSchema"],
  ["valid/record_program_door_payment_payload.json", "recordProgramDoorPaymentCallablePayloadSchema"],
  ["invalid/record_event_door_payment_link.json", "recordEventDoorPaymentCallablePayloadSchema"],
  ["invalid/send_event_offer_payment_request_no_lane.json", "sendEventOfferPaymentRequestCallablePayloadSchema"],
  ["invalid/attested_guest_payment_missing_reference.json", "attestedGuestPaymentDocumentSchema"],
  ["invalid/attested_guest_payment_door_with_terms.json", "attestedGuestPaymentDocumentSchema"],
  ["invalid/attested_guest_payment_offer_without_contact.json", "attestedGuestPaymentDocumentSchema"],
  ["invalid/attested_guest_payment_provider_confirmation.json", "attestedGuestPaymentDocumentSchema"],
  ["valid/host_membership_payment.json", "hostMembershipPaymentDocumentSchema"],
  ["invalid/host_membership_payment_wrong_purpose.json", "hostMembershipPaymentDocumentSchema"],
  ["invalid/host_membership_payment_bad_receipt.json", "hostMembershipPaymentDocumentSchema"],
  ["valid/photo_prompt_answer.json", "photoPromptAnswerSchema"],
  ["valid/place_details_payload.json", "placeDetailsCallablePayloadSchema"],
  ["valid/place_details_response.json", "placeDetailsCallableResponseSchema"],
  ["valid/places_autocomplete_payload.json", "placesAutocompleteCallablePayloadSchema"],
  ["valid/places_autocomplete_response.json", "placesAutocompleteCallableResponseSchema"],
  ["valid/profile_photo.json", "profilePhotoSchema"],
  ["valid/profile_prompt_answer.json", "profilePromptAnswerSchema"],
  ["valid/apply_program_function_invitations_payload.json",
    "applyProgramFunctionInvitationsCallablePayloadSchema"],
  ["valid/issue_program_household_rsvp_link_payload.json",
    "issueProgramHouseholdRsvpLinkCallablePayloadSchema"],
  ["valid/submit_program_household_rsvp_payload.json",
    "submitProgramHouseholdRsvpCallablePayloadSchema"],
  ["valid/record_program_function_rsvp_payload.json",
    "recordProgramFunctionRsvpCallablePayloadSchema"],
  ["valid/program_door_journal_doc.json", "programDoorJournalDocumentSchema"],
  ["valid/program_function_guest_doc.json", "programFunctionGuestDocumentSchema"],
  ["valid/program_guest_doc.json", "programGuestDocumentSchema"],
  ["valid/program_guest_id_doc.json", "programGuestIdDocumentSchema"],
  ["invalid/program_guest_id_doc_invalid.json", "programGuestIdDocumentSchema"],
  ["valid/program_vendor_bill_doc.json", "programVendorBillDocumentSchema"],
  ["invalid/program_vendor_bill_doc_invalid.json", "programVendorBillDocumentSchema"],
  ["valid/program_hamper_doc.json", "programHamperDocumentSchema"],
  ["invalid/program_hamper_doc_invalid.json", "programHamperDocumentSchema"],
  ["valid/program_assistant_run_doc.json", "programAssistantRunDocumentSchema"],
  ["invalid/program_assistant_run_doc_invalid.json", "programAssistantRunDocumentSchema"],
  ["valid/program_assistant_budget_doc.json", "programAssistantBudgetDocumentSchema"],
  ["invalid/program_assistant_budget_doc_invalid.json", "programAssistantBudgetDocumentSchema"],
  ["valid/event_host_photo_doc.json", "eventHostPhotoDocumentSchema"],
  ["invalid/event_host_photo_doc_invalid.json", "eventHostPhotoDocumentSchema"],
  ["valid/program_photo_doc.json", "programPhotoDocumentSchema"],
  ["invalid/program_photo_doc_invalid.json", "programPhotoDocumentSchema"],
  ["valid/program_whatsapp_endpoint_index_doc.json", "programWhatsappEndpointIndexDocumentSchema"],
  ["invalid/program_whatsapp_endpoint_index_doc_invalid.json", "programWhatsappEndpointIndexDocumentSchema"],
  ["valid/program_whatsapp_thread_doc.json", "programWhatsappThreadDocumentSchema"],
  ["invalid/program_whatsapp_thread_doc_invalid.json", "programWhatsappThreadDocumentSchema"],
  ["valid/program_whatsapp_message_doc.json", "programWhatsappMessageDocumentSchema"],
  ["invalid/program_whatsapp_message_doc_invalid.json", "programWhatsappMessageDocumentSchema"],
  ["valid/program_whatsapp_reply_operation_doc.json", "programWhatsappReplyOperationDocumentSchema"],
  ["invalid/program_whatsapp_reply_operation_doc_invalid.json", "programWhatsappReplyOperationDocumentSchema"],
  ["valid/program_whatsapp_canned_reply_doc.json", "programWhatsappCannedReplyDocumentSchema"],
  ["invalid/program_whatsapp_canned_reply_doc_invalid.json", "programWhatsappCannedReplyDocumentSchema"],
  ["valid/program_assistant_settings_doc.json", "programAssistantSettingsDocumentSchema"],
  ["invalid/program_assistant_settings_doc_invalid.json", "programAssistantSettingsDocumentSchema"],
  ["valid/program_guest_group_doc.json", "programGuestGroupDocumentSchema"],
  ["valid/program_household_doc.json", "programHouseholdDocumentSchema"],
  ["valid/program_staff_grant_doc.json", "programStaffGrantDocumentSchema"],
  ["valid/program_staff_invite_doc.json", "programStaffInviteDocumentSchema"],
  ["valid/confirm_program_whatsapp_payload.json", "confirmProgramWhatsappCallablePayloadSchema"],
  ["invalid/confirm_program_whatsapp_payload_no_terms.json", "confirmProgramWhatsappCallablePayloadSchema"],
  ["valid/program_room_block_doc.json", "programRoomBlockDocumentSchema"],
  ["valid/program_stay_doc.json", "programStayDocumentSchema"],
  ["valid/program_travel_leg_doc.json", "programTravelLegDocumentSchema"],
  ["valid/record_program_door_journal_payload.json", "recordProgramDoorJournalCallablePayloadSchema"],
  ["valid/public_organizer_doc.json", "publicOrganizerDocumentSchema"],
  ["valid/public_event_doc.json", "publicEventDocumentSchema"],
  ["valid/public_profile_doc.json", "publicProfileDocumentSchema"],
  ["valid/rate_limit_doc.json", "rateLimitDocumentSchema"],
  ["valid/record_event_invite_link_open_payload.json", "recordEventInviteLinkOpenCallablePayloadSchema"],
  ["valid/report_doc.json", "reportDocumentSchema"],
  ["valid/report_user_payload.json", "reportUserCallablePayloadSchema"],
  ["valid/reset_match_unread_count_client_write.json", "resetMatchUnreadCountClientWriteSchema"],
  ["valid/review_doc.json", "reviewDocumentSchema"],
  ["valid/saved_event_doc.json", "savedEventDocumentSchema"],
  ["valid/seed_event_manifest_doc.json", "seedEventManifestDocumentSchema"],
  ["valid/self_check_in_attendance_payload.json", "selfCheckInAttendanceCallablePayloadSchema"],
  ["valid/set_event_success_accountability_resolution_payload.json", "setEventSuccessAccountabilityResolutionCallablePayloadSchema"],
  ["valid/send_event_broadcast_payload.json", "sendEventBroadcastCallablePayloadSchema"],
  ["valid/send_event_broadcast_response.json", "sendEventBroadcastCallableResponseSchema"],
  ["valid/set_organizer_notification_preference_payload.json", "setOrganizerNotificationPreferenceCallablePayloadSchema"],
  ["valid/stripe_checkout_session_response.json", "stripeCheckoutSessionCallableResponseSchema"],
  ["valid/stripe_host_onboarding_link_response.json", "stripeHostOnboardingLinkCallableResponseSchema"],
  ["valid/submit_event_success_wingman_request_payload.json", "submitEventSuccessWingmanRequestCallablePayloadSchema"],
  ["valid/swipe_doc.json", "swipeDocumentSchema"],
  ["valid/transport_trip_doc.json", "transportTripDocumentSchema"],
  ["valid/transport_trip_snapshot_doc.json", "transportTripDocumentSchema"],
  ["valid/transport_vehicle_assignment_doc.json", "transportVehicleAssignmentDocumentSchema"],
  ["valid/unblock_user_payload.json", "unblockUserCallablePayloadSchema"],
  ["valid/update_organizer_payload.json", "updateOrganizerCallablePayloadSchema"],
  ["valid/update_event_payload.json", "updateEventCallablePayloadSchema"],
  ["valid/update_event_review_payload.json", "updateEventReviewCallablePayloadSchema"],
  ["valid/update_user_profile_patch.json", "updateUserProfileCallablePayloadSchema"],
  ["valid/uploaded_photo.json", "uploadedPhotoSchema"],
  ["valid/upsert_organizer_campaign_program_selection_payload.json", "upsertOrganizerCampaignCallablePayloadSchema"],
  ["valid/organizer_moment_doc.json", "organizerMomentDocumentSchema"],
  ["valid/organizer_moment_run_doc.json", "organizerMomentRunDocumentSchema"],
  ["valid/organizer_moment_send_doc.json", "organizerMomentSendDocumentSchema"],
  ["valid/upsert_organizer_moment_payload.json", "upsertOrganizerMomentCallablePayloadSchema"],
  ["valid/organizer_moment_action_payload.json", "organizerMomentActionCallablePayloadSchema"],
  ["valid/run_organizer_moment_payload.json", "runOrganizerMomentCallablePayloadSchema"],
  ["valid/organizer_moment_response.json", "organizerMomentCallableResponseSchema"],
  ["valid/run_organizer_moment_response.json", "runOrganizerMomentCallableResponseSchema"],
  ["valid/user_analytics_response.json", "userAnalyticsCallableResponseSchema"],
  ["valid/user_profile_doc.json", "userProfileDocumentSchema"],
  ["invalid/activity_preferences_invalid_version.json", "activityPreferencesSchema"],
  ["invalid/admin_grant_organizer_entitlement_payload_bad_sku.json", "adminGrantOrganizerEntitlementCallablePayloadSchema"],
  ["invalid/admin_revoke_organizer_entitlement_grant_payload_missing_grant.json", "adminRevokeOrganizerEntitlementGrantCallablePayloadSchema"],
  ["invalid/get_organizer_entitlement_payload_missing_organizer.json", "getOrganizerEntitlementCallablePayloadSchema"],
  ["invalid/create_chat_message_empty_client_write.json", "createChatMessageClientWriteSchema"],
  ["invalid/create_event_review_invalid_rating.json", "createEventReviewCallablePayloadSchema"],
  ["invalid/event_doc_invalid_pace.json", "eventDocumentSchema"],
  ["invalid/event_program_doc_with_listing.json", "eventDocumentSchema"],
  ["invalid/event_live_position_invalid_latitude.json", "eventLivePositionDocumentSchema"],
  ["invalid/event_success_unit_outcomes_multiple_values.json", "eventSuccessUnitOutcomesDocumentSchema"],
  ["invalid/external_event_doc_enables_catch_booking.json", "externalEventDocumentSchema"],
  ["invalid/organizer_public_page_doc_with_events_in_listing.json", "organizerPublicPageDocumentSchema"],
  ["invalid/organizer_public_page_doc_contact_field.json", "organizerPublicPageDocumentSchema"],
  ["invalid/organizer_public_page_doc_logo_not_https.json", "organizerPublicPageDocumentSchema"],
  ["invalid/public_organizer_doc_contact_field.json", "publicOrganizerDocumentSchema"],
  ["invalid/public_event_doc_private_counts.json", "publicEventDocumentSchema"],
  ["invalid/event_public_page_doc_balanced_label.json", "eventPublicPageDocumentSchema"],
  ["invalid/event_public_page_doc_dating_field.json", "eventPublicPageDocumentSchema"],
  ["invalid/city_plans_doc_dating_activity.json", "cityPlansDocumentSchema"],
  ["invalid/city_plans_doc_contact_field.json", "cityPlansDocumentSchema"],
  ["invalid/organizer_directory_doc_contact_field.json", "organizerDirectoryDocumentSchema"],
  ["invalid/listing_request_free_text_demand.json", "listingRequestHTTPRequestSchema"],
  ["invalid/listing_request_type_mismatched_verification.json", "listingRequestHTTPRequestSchema"],
  ["invalid/takedown_request_doc_case_id_not_opaque.json", "takedownRequestDocumentSchema"],
  ["invalid/join_waitlist_request_missing_city.json", "joinWaitlistHTTPRequestSchema"],
  ["invalid/join_waitlist_request_member_missing_email.json", "joinWaitlistHTTPRequestSchema"],
  ["invalid/join_waitlist_request_whatsapp_host.json", "joinWaitlistHTTPRequestSchema"],
  ["invalid/join_waitlist_request_city_id_not_catalog_shape.json", "joinWaitlistHTTPRequestSchema"],
  ["invalid/join_waitlist_request_unknown_city_source.json", "joinWaitlistHTTPRequestSchema"],
  ["invalid/city_interest_doc_contact_key.json", "cityInterestDocumentSchema"],
  ["invalid/join_waitlist_request_whatsapp_marketing_unset.json", "joinWaitlistHTTPRequestSchema"],
  ["invalid/join_waitlist_request_whatsapp_new_plans_city.json", "joinWaitlistHTTPRequestSchema"],
  ["invalid/join_waitlist_request_weddings_member.json", "joinWaitlistHTTPRequestSchema"],
  ["invalid/join_waitlist_request_host_missing_contact.json", "joinWaitlistHTTPRequestSchema"],
  ["invalid/host_response_summary_offer_draft.json", "hostResponseSummaryDocumentSchema"],
  ["invalid/join_waitlist_response_missing_ok.json", "joinWaitlistHTTPResponseSchema"],
  ["invalid/organizer_attention_item_embedded_predicate.json", "organizerAttentionItemDocumentSchema"],
  ["invalid/organizer_entitlement_doc_unknown_sku.json", "organizerEntitlementsDocumentSchema"],
  ["invalid/organizer_entitlement_doc_negative_meter.json", "organizerEntitlementsDocumentSchema"],
  ["invalid/organizer_entitlement_response_missing_catalog.json", "organizerEntitlementCallableResponseSchema"],
  ["invalid/places_autocomplete_short_input.json", "placesAutocompleteCallablePayloadSchema"],
  ["invalid/profile_photo_invalid_storage_path.json", "profilePhotoSchema"],
  ["invalid/profile_prompt_answer_overlong.json", "profilePromptAnswerSchema"],
  ["invalid/program_function_guest_doc_bad_rsvp.json", "programFunctionGuestDocumentSchema"],
  ["invalid/record_program_function_rsvp_payload_bad_status.json",
    "recordProgramFunctionRsvpCallablePayloadSchema"],
  ["invalid/organizer_moment_doc_bad_status.json",
    "organizerMomentDocumentSchema"],
  ["invalid/upsert_organizer_moment_payload_bad_initiation.json",
    "upsertOrganizerMomentCallablePayloadSchema"],
  ["invalid/organizer_moment_send_doc_bad_reason.json",
    "organizerMomentSendDocumentSchema"],
  ["invalid/program_door_journal_doc_bad_action.json", "programDoorJournalDocumentSchema"],
  ["invalid/program_function_guest_doc_missing_function.json", "programFunctionGuestDocumentSchema"],
  ["invalid/program_guest_group_doc_bad_count.json", "programGuestGroupDocumentSchema"],
  ["invalid/program_stay_doc_bad_status.json", "programStayDocumentSchema"],
  ["invalid/record_program_door_journal_payload_empty_operations.json", "recordProgramDoorJournalCallablePayloadSchema"],
  ["invalid/reset_match_unread_count_multiple_users.json", "resetMatchUnreadCountClientWriteSchema"],
  ["invalid/send_event_broadcast_invalid_audience.json", "sendEventBroadcastCallablePayloadSchema"],
  ["invalid/swipe_doc_invalid_reaction_target.json", "swipeDocumentSchema"],
  ["invalid/update_organizer_empty_fields.json", "updateOrganizerCallablePayloadSchema"],
  ["invalid/update_event_empty_fields.json", "updateEventCallablePayloadSchema"],
  ["invalid/update_user_profile_empty_patch.json", "updateUserProfileCallablePayloadSchema"],
  ["invalid/update_user_profile_height_out_of_range.json", "updateUserProfileCallablePayloadSchema"],
  ["invalid/update_user_profile_invalid_email.json", "updateUserProfileCallablePayloadSchema"],
  ["invalid/uploaded_photo_invalid_position.json", "uploadedPhotoSchema"],
  ["invalid/user_profile_legacy_bio.json", "userProfileDocumentSchema"],
]);

export function checkSchemaFixtures({root = repoRoot} = {}) {
  const errors = [];
  const fixtureRoot = path.join(root, "contracts/fixtures");
  const actualFixturePaths = collectFixturePaths(fixtureRoot);
  const declaredFixturePaths = fixtureSchemaCases.map(([fixturePath]) => fixturePath);
  const declaredSet = new Set(declaredFixturePaths);
  const actualSet = new Set(actualFixturePaths);

  for (const fixturePath of declaredFixturePaths) {
    if (declaredFixturePaths.indexOf(fixturePath) !== declaredFixturePaths.lastIndexOf(fixturePath)) {
      errors.push(`${fixturePath}: fixture is declared more than once.`);
    }
    if (!actualSet.has(fixturePath)) {
      errors.push(`${fixturePath}: fixture declaration has no matching file.`);
    }
  }
  for (const fixturePath of actualFixturePaths) {
    if (!declaredSet.has(fixturePath)) {
      errors.push(`${fixturePath}: fixture is not declared in check_schema_fixtures.mjs.`);
    }
  }

  const ajv = new Ajv({allErrors: true, strict: false});
  addFormats(ajv);
  const validators = new Map();

  for (const [fixturePath, schemaExportName] of fixtureSchemaCases) {
    const schema = schemaRegistry[schemaExportName];
    if (schema == null) {
      errors.push(`${fixturePath}: schema export ${schemaExportName} does not exist.`);
      continue;
    }
    const absoluteFixturePath = path.join(fixtureRoot, fixturePath);
    if (!fs.existsSync(absoluteFixturePath)) continue;
    let data;
    try {
      data = JSON.parse(fs.readFileSync(absoluteFixturePath, "utf8"));
    } catch (error) {
      errors.push(`${fixturePath}: ${error.message}`);
      continue;
    }

    let validate = validators.get(schemaExportName);
    if (!validate) {
      validate = ajv.compile(schema);
      validators.set(schemaExportName, validate);
    }
    const expectedValid = fixturePath.startsWith("valid/");
    const isValid = validate(data);
    if (isValid !== expectedValid) {
      errors.push(
        `${fixturePath}: expected ${expectedValid ? "valid" : "invalid"} ` +
        `for ${schemaExportName}; got ${isValid ? "valid" : "invalid"} ` +
        `${formatAjvErrors(validate.errors)}`,
      );
    }
  }

  return {
    ok: errors.length === 0,
    errors,
    fixtureCount: actualFixturePaths.length,
    validFixtureCount: actualFixturePaths.filter((fixturePath) =>
      fixturePath.startsWith("valid/")
    ).length,
    invalidFixtureCount: actualFixturePaths.filter((fixturePath) =>
      fixturePath.startsWith("invalid/")
    ).length,
  };
}

function collectFixturePaths(fixtureRoot) {
  return ["valid", "invalid"].flatMap((kind) => {
    const directory = path.join(fixtureRoot, kind);
    if (!fs.existsSync(directory)) return [];
    return fs.readdirSync(directory)
      .filter((entry) => entry.endsWith(".json"))
      .map((entry) => `${kind}/${entry}`)
      .sort((a, b) => a.localeCompare(b));
  });
}

function formatAjvErrors(errors) {
  if (!errors || errors.length === 0) return "";
  return errors
    .slice(0, 5)
    .map((error) => {
      const location = error.instancePath || "/";
      return `${location} ${error.message ?? "failed validation"}`;
    })
    .join("; ");
}

function runCli() {
  const result = checkSchemaFixtures();
  if (!result.ok) {
    for (const error of result.errors) console.error(error);
    process.exitCode = 1;
    return;
  }
  console.log(
    `Schema fixture check passed ` +
    `(fixtures=${result.fixtureCount}, valid=${result.validFixtureCount}, ` +
    `invalid=${result.invalidFixtureCount}).`,
  );
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  runCli();
}
