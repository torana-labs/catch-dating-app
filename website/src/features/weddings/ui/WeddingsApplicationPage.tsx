import {WeddingsApplicationView} from "./sections/weddingsApplicationSections";
import {useWeddingsApplicationController} from "../controllers/useWeddingsController";
import type {WeddingsStart, WeddingsStepOneDraft, WeddingsSubmit} from "../model/weddingsModel";
import {startWeddingsApplication, submitWeddingsApplication} from "../api/weddingsSubmit";

/**
 * The pilot application (/weddings/apply/, the RbWebWeddingsApply board).
 * Send posts to the site's waitlist route as a weddings programme
 * application, and Continue on step 1 posts that step first; stories and
 * tests pass their own `submit` and `start`.
 */
export function WeddingsApplicationPage({submit = submitWeddingsApplication, start = startWeddingsApplication, initialStepOne}: {
  submit?: WeddingsSubmit;
  start?: WeddingsStart;
  initialStepOne?: WeddingsStepOneDraft | null;
} = {}) {
  const application = useWeddingsApplicationController({submit, start, initialStepOne});
  return <WeddingsApplicationView application={application} />;
}
