/**
 * Whether Catch sells new prepaid memberships (#2717).
 *
 * A prepaid member pays each period up front, so they need a way to renew
 * before their period ends. The server takes renewals today, but no guest
 * screen starts one yet, so selling new prepaid memberships stays closed:
 * a member could pay once and then lose their benefits three days after
 * the period ends with no way to pay again. Open this in the change that
 * ships the member-facing renewal path. Renewals of existing prepaid
 * members are never closed by it.
 */
let open = false;

/** True once new prepaid memberships may be enabled and sold. */
export function prepaidSalesOpen(): boolean {
  return open;
}

/**
 * Tests only: open (or close) new prepaid sales.
 * @internal Tests open prepaid sales, which are off.
 */
export function setPrepaidSalesOpenForTests(value: boolean): void {
  open = value;
}
