import type {OrganizerFormPaymentDocument as Payment} from
  "../../../platform/generated/firestoreAdminTypes";
import {type CheckoutAuthority, type CheckoutMerchant} from
  "../checkout/checkoutProcessor";

export type FormPaymentMerchant = CheckoutMerchant;

export type FormPaymentAuthority = CheckoutAuthority<Payment>;
