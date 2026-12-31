/** One phone-code request's own place for Firebase's invisible reCAPTCHA. */
export interface RecaptchaSlot {
  readonly element: HTMLElement;
  /** Takes the element away. Safe to call twice. */
  remove: () => void;
}

/**
 * A fresh element inside the page's reCAPTCHA container. Google refuses to
 * draw a second reCAPTCHA in an element it has used, and Firebase's `clear()`
 * leaves an invisible one's element behind, so sending another code from the
 * same page needs a new element each time.
 */
export function recaptchaSlot(containerId: string): RecaptchaSlot {
  const container = document.getElementById(containerId);
  if (!container) throw new TypeError(`no reCAPTCHA container #${containerId}`);
  const element = document.createElement("div");
  container.append(element);
  return {element, remove: () => element.remove()};
}
