import {hostedPaymentFormResponse} from "../../../src/server/hostedPaymentForm";
export const dynamic = "force-dynamic";
/** Posts an app guest's payment form to the provider; see hostedPaymentForm. */
export function GET() {
  return hostedPaymentFormResponse();
}
