import {useSenderPreferencesController} from "./useSenderPreferencesController";
import {rcsPreferencePort} from "../model/rcsPreferencePort";

export function useEventRcsPreferencesController(eventId: string, attendeeId: string) {
  return useSenderPreferencesController(rcsPreferencePort, eventId, attendeeId);
}
