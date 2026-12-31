import {phoneFieldCopy} from "@catch/web-data/phone";
import {activePhoneCountry} from "./markets";

export {isPhoneCode, phoneCodeCopy, phoneCodeResendSeconds, phoneFieldCopy} from "@catch/web-data/phone";

/** What every CatchPhoneCodeStep on the website shares: its phone field's words and country. */
export const phoneStepField = {fieldCopy: phoneFieldCopy, countryCode: activePhoneCountry} as const;
