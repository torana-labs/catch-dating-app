import type {EventSuccessUnitKind} from "../../formats/assignmentTopology";
import {unitSingularLabel} from "../../formats/assignmentTopology";

// Why a guest has their table, group or partner, in words the guest reads
// beside its name and size (whySummary). None of them says who is interested
// in whom, or that anyone was a fallback; whyCodes keeps the exact reason for
// the Host app.

const HOST_CHOICE = "host_override_v1";

/** Why a guest is in one group. */
export function groupReason(params: {
  unitKind: EventSuccessUnitKind;
  source: string;
  groupSize: number;
  mutualDyadCount: number;
}): string {
  const unit = unitSingularLabel(params.unitKind).toLowerCase();
  if (params.source === HOST_CHOICE) return `Your host chose this ${unit} for you.`;
  if (params.groupSize < 2) return `This is your ${unit}.`;
  return params.mutualDyadCount > 0 ?
    "We mixed people so more of you meet someone you like." :
    "A mix of people for you to meet.";
}

/** Why a guest has this partner for one round. */
export function partnerReason(params: {
  compatibility: string;
  source: string;
  repeatedPeer: boolean;
}): string {
  if (params.source === HOST_CHOICE) return "Your host chose this partner for you.";
  if (params.repeatedPeer) return "You’re paired again this round.";
  return params.compatibility === "questionnaire_match" ?
    "We matched you on your answers." : "Someone new for you to meet.";
}

/** Why a guest changes place, for all their rounds together. */
export function changingReason(roundCount: number,
  unitKind: EventSuccessUnitKind | "partners"): string {
  const unit = unitKind === "partners" ? "partner" :
    unitSingularLabel(unitKind).toLowerCase();
  return roundCount === 1 ? `This is your ${unit}.` :
    `You change ${unit}s so you meet more people.`;
}

/** Why a guest sits a round out. */
export function sitOutReason(sharesCourt: boolean): string {
  return sharesCourt ?
    "Sitting out this round to share court time. Mix in the common area." :
    "You sit this round out so everyone gets a fair turn.";
}
