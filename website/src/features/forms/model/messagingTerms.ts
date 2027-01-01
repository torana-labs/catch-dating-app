import type {PublicOrganizerForm} from "../../../shared/firebase/forms";

type TermsVersion = NonNullable<PublicOrganizerForm["messagingOffer"]>["termsVersion"];

/** The versions that ask once for each kind of message; the first asked once per sender. */
export function asksPerPurpose(termsVersion: TermsVersion | undefined):
  termsVersion is "form-whatsapp-v2" | "form-whatsapp-v3" {
  return termsVersion === "form-whatsapp-v2" || termsVersion === "form-whatsapp-v3";
}
