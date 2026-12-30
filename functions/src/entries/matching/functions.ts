// The Functions this area deploys. src/index.ts re-exports this file
// (read by functions/scripts/functionExports.cjs).

export {fetchSwipeCandidates} from "../../domain/connections/matching/fetchSwipeCandidates";
export {
  onMatchCreated,
  onMessageCreated,
  onSwipeCreated,
} from "./wiring/matchTriggers";
