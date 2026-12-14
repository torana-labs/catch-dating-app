/**
 * Reversible, non-secret correlation within Gupshup's alphanumeric limit,
 * used by approval-notification SMS. The event-assistance SMS delivery
 * reports that also read it back retired with SMS event messages (#1060).
 */
export function smsProviderCorrelation(attemptId: string): string {
  if (!/^attempt:[a-f0-9]{64}$/.test(attemptId)) {
    throw new Error("Invalid SMS attempt correlation");
  }
  // msg_id is correlation, NOT provider idempotency or authentication.
  return "catchSms1" + attemptId.slice("attempt:".length);
}
