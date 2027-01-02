import type {ProgramFunctionGuestDocument} from
  "../../../platform/generated/firestoreAdminTypes";

/** What a party was expected to be, once the door changed its number. */
export type DoorParty = NonNullable<ProgramFunctionGuestDocument["doorParty"]>;

/** The part of a join row these rules read and change. */
export interface PartyState {
  attendanceStatus: ProgramFunctionGuestDocument["attendanceStatus"];
  partySize: number | null;
  doorParty: DoorParty | null;
}

/**
 * The door app sends a party's new number and its check-in one right after
 * the other. A number that is further from the check-in than this was a
 * change of plan, such as a family that called before they left.
 */
const onePressMillis = 2 * 60_000;

const sameMoment = (party: DoorParty, atMillis: number) =>
  Math.abs(atMillis - party.changedAtMillis) <= onePressMillis;

/**
 * The state after the door changes a party's number. `promised` says whether
 * the guest answered that they come: only then was a number expected.
 */
export function resizeParty(state: PartyState, partySize: number,
  atMillis: number, promised: boolean): PartyState {
  if (!promised) return {...state, partySize, doorParty: null};
  const keeps = state.doorParty !== null &&
    (state.attendanceStatus === "checkedIn" ||
      sameMoment(state.doorParty, atMillis));
  return {...state, partySize, doorParty: {
    expected: keeps ? state.doorParty!.expected : state.partySize ?? 1,
    changedAtMillis: atMillis}};
}

/** The state after a check-in: a number changed long before it stands as
 *  what was expected. */
export function checkInParty(state: PartyState, atMillis: number): PartyState {
  return {...state, attendanceStatus: "checkedIn",
    doorParty: state.doorParty && sameMoment(state.doorParty, atMillis) ?
      state.doorParty : null};
}

/** The state after a check-in is undone: the party is expected as before. */
export function undoParty(state: PartyState): PartyState {
  return {attendanceStatus: "expected", doorParty: null,
    partySize: state.doorParty?.expected ?? state.partySize};
}

/** How many heads a row promised, whatever number came. */
export function expectedHeads(row: {attendanceStatus: string;
  partySize?: number | null; doorParty?: DoorParty | null}): number {
  return row.attendanceStatus === "checkedIn" && row.doorParty ?
    row.doorParty.expected : row.partySize ?? 1;
}
