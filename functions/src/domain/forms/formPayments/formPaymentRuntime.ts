import {formPaymentPlatform} from "../../payments/formPayments/formPaymentPlatform";
import {FormPaymentProcessor} from "./formPaymentProcessor";

/**
 * The partner platform with the processor that settles form payments, on
 * the newest partner config or the exact version a record pinned.
 */
export async function formPaymentRuntime(configurationVersion?: string) {
  const platform = await formPaymentPlatform(configurationVersion);
  return {...platform, processor: new FormPaymentProcessor(platform)};
}
