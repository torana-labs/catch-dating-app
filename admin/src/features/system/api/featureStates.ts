import list from "../../../../../tool/firebase/feature_states.json";

export type FeatureState = "on" | "test" | "off" | "unfinished" | "parked";

/** One feature in the on/off list. Everything but `on` says why, what is next and when to look again. */
export interface FeatureStateEntry {
  id: string;
  title: string;
  for: string;
  state: FeatureState;
  why?: string;
  next?: string;
  waitingOn?: string;
  review?: string;
  gates?: string[];
  code?: string;
}

/**
 * The one list of what is switched on. tool/firebase/feature_states.mjs checks it on every
 * change and compares it with production every day, so this page needs no read of its own.
 */
export const featureStates = list.features as FeatureStateEntry[];
