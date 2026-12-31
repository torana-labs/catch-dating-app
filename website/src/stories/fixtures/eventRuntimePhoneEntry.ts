import type {EventRuntimeController} from "../../features/eventRuntime/ui/EventRuntimePage";

const empty = () => undefined;

/**
 * The /join/ page before the guest is known: the phone-number entry with no
 * event loaded yet. Only the phone stage's fields are real; the stage draws
 * nothing else, so the rest of the controller stays out.
 */
export const eventRuntimePhoneEntry = {
  stage: "phone",
  bootstrap: null,
  pending: false,
  status: {message: "", tone: ""},
  phoneNumber: "",
  recaptchaContainerId: "preview-recaptcha",
  handlePhoneSubmit: (event: {preventDefault: () => void}) => event.preventDefault(),
  setPhoneNumber: empty,
} as unknown as EventRuntimeController;
