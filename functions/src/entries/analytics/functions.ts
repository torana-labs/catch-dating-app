// The Functions this area deploys. src/index.ts re-exports this file
// (read by functions/scripts/functionExports.cjs).

export {
  adminGetHostAnalytics,
  getHostAnalytics,
} from "../../domain/insights/analytics/hostAnalytics";
export {
  adminGetUserAnalytics,
  getUserAnalytics,
} from "../../domain/insights/analytics/userAnalytics";
export {
  recordOrganizerAnalyticsEvent,
} from "../../domain/insights/analytics/organizerAnalyticsEvents";
export {setOrganizerTrackingSettings} from "../../domain/insights/analytics/organizerTrackingSettings";
