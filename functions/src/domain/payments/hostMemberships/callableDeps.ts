import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {requireOrganizerManager} from "../../../platform/access/organizerManagerAuthority";
import {
  defaultHostMembershipRuntime,
  type HostMembershipRuntime,
} from "./runtime";
import {
  prepaidPaymentExecutionFor,
  type PrepaidPaymentProcessor,
} from "./prepaidRuntime";

export interface HostMembershipCallableDeps extends HostMembershipRuntime {
  checkRateLimit: typeof checkRateLimit;
  requireManager: typeof requireOrganizerManager;
  /** The shared checkout processor for one prepaid period payment. */
  prepaidExecution: (input: {db: FirebaseFirestore.Firestore;
    paymentId: string}) => Promise<PrepaidPaymentProcessor>;
}

export const defaultHostMembershipCallableDeps: HostMembershipCallableDeps = {
  ...defaultHostMembershipRuntime,
  checkRateLimit,
  requireManager: requireOrganizerManager,
  prepaidExecution: (input) => prepaidPaymentExecutionFor(input),
};
