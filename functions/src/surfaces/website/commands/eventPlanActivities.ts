import type {PlanEventCallablePayload} from "../../../platform/generated/planEventCallablePayload";

type Activity = NonNullable<PlanEventCallablePayload["input"]["activity"]>;

/**
 * Each activity's format, as the Host app's activity picker saves it
 * (packages/kernel/lib/activity_taxonomy.dart; planEvent.test.ts compares).
 */
export const ACTIVITY_FORMATS: Readonly<Record<Activity, {interactionModel: string; defaultPlaybookId: string}>> = {
  socialRun: {interactionModel: "pacePods", defaultPlaybookId: "social_run_light"},
  running: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  walking: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  cycling: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  spinClass: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  yoga: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  strengthTraining: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  pickleball: {interactionModel: "pairedRotations", defaultPlaybookId: "pickleball_rotations"},
  padel: {interactionModel: "pairedRotations", defaultPlaybookId: "pickleball_rotations"},
  tennis: {interactionModel: "pairedRotations", defaultPlaybookId: "pickleball_rotations"},
  badminton: {interactionModel: "pairedRotations", defaultPlaybookId: "pickleball_rotations"},
  pubQuiz: {interactionModel: "teamRotations", defaultPlaybookId: "pub_quiz_team_mixer"},
  dinner: {interactionModel: "seatedTable", defaultPlaybookId: "dinner_table_mixer"},
  barCrawl: {interactionModel: "routeStops", defaultPlaybookId: "bar_crawl_route"},
  singlesMixer: {interactionModel: "freeFormMixer", defaultPlaybookId: "algorithmic_mixer_reveal"},
  openActivity: {interactionModel: "openFormat", defaultPlaybookId: "host_led_social"},
};

/** Runs, walks and rides: the activities with a distance and a pace. */
export const DISTANCE_ACTIVITIES: ReadonlySet<string> = new Set(["socialRun", "running", "walking", "cycling"]);
