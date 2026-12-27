// The Functions this area deploys. src/index.ts re-exports this file
// (read by functions/scripts/functionExports.cjs).

export {exploreSearch} from "../../domain/discovery/search/exploreSearch";
export {
  syncAlgoliaEventIndex,
  syncAlgoliaOrganizerIndex,
} from "../../domain/discovery/search/algoliaExploreIndex";
