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
 * the other, but on a slow network the check-in waits for the number to
 * arrive. A number further from the check-in than this was a change of plan,
 * such as a family that called before they left.
 */
const onePressMillis = 15 * 60_000;

/**
 * The state after the door changes a party's number. `promised` says whether
 * the guest answered that they come: only then was a number expected.
 */
export function resizeParty(state: PartyState, partySize: number,
  atMillis: number, promised: boolean): PartyState {
  if (!promised) return {...state, partySize, doorParty: null};
  const {doorParty} = state;
  const expected = doorParty?.expected ?? state.partySize ?? 1;
  if (state.attendanceStatus === "checkedIn") {
    // A change of plan that an offline phone sends after the party came.
    if (doorParty && atMillis < doorParty.atMillis - onePressMillis) {
      return {...state, doorParty: {...doorParty, expected: partySize}};
    }
    return {...state, partySize, doorParty: {expected,
      atMillis: doorParty?.atMillis ?? atMillis}};
  }
  const again = doorParty !== null &&
    Math.abs(atMillis - doorParty.atMillis) <= onePressMillis;
  return {...state, partySize, doorParty: {
    expected: again ? expected : state.partySize ?? 1, atMillis}};
}

/** The state after a check-in: a number changed long before it stands as
 *  what was expected. */
export function checkInParty(state: PartyState, atMillis: number): PartyState {
  const {doorParty} = state;
  return {...state, attendanceStatus: "checkedIn",
    doorParty: doorParty &&
      Math.abs(atMillis - doorParty.atMillis) <= onePressMillis ?
      {...doorParty, atMillis} : null};
}

/** The state after a party is marked as not come. A number changed in the
 *  same moment counted nobody in, so the one before it stands. */
export function noShowParty(state: PartyState, atMillis: number): PartyState {
  const {doorParty} = state;
  return {attendanceStatus: "noShow", doorParty: null,
    partySize: doorParty &&
      Math.abs(atMillis - doorParty.atMillis) <= onePressMillis ?
      doorParty.expected : state.partySize};
}

/** The state after a check-in is undone: the party is expected as before. */
export function undoParty(state: PartyState): PartyState {
  return {attendanceStatus: "expected", doorParty: null,
    partySize: state.doorParty?.expected ?? state.partySize};
}

/** The number a guest answered, whatever number came; null if they gave
 *  none. */
export function answeredPartySize(row: {attendanceStatus?: unknown;
  partySize?: number | null; doorParty?: DoorParty | null}): number | null {
  return row.attendanceStatus === "checkedIn" && row.doorParty ?
    row.doorParty.expected : row.partySize ?? null;
}

/** How many heads a row promised, whatever number came. */
export const expectedHeads = (row: Parameters<typeof answeredPartySize>[0]) =>
  answeredPartySize(row) ?? 1;
