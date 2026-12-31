// CSS- and React-free entry point (@catch/web-ui/phone): the one mobile number
// check. Its country metadata loads when a phone field is touched
// (loadCatchPhone).
export {
  catchPhoneCheck,
  catchPhoneCountries,
  catchPhoneCountryOf,
  catchPhoneDialCode,
  catchPhoneDisplay,
  catchPhoneE164,
  catchPhoneReady,
  loadCatchPhone,
  onCatchPhoneReady,
} from "./catchPhone";
export type {CatchPhoneCheck, CatchPhoneCountry, CatchPhoneCountryCode, CatchPhoneProblem} from "./catchPhoneTypes";
