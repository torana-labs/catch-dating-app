import {phoneCodeCopy} from "@content/phoneField";
import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {MemoryRouter, Route, Routes} from "react-router";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import type {PublicFormQuestion} from "../model/publicFormModel";
import {publicFormsCopy} from "../../../content/forms";

const usePublicFormController = vi.hoisted(() => vi.fn());
vi.mock("../controllers/usePublicFormController", () => ({usePublicFormController}));
const formApi = vi.hoisted(() => ({
  getPublicOrganizerForm: vi.fn(), beginOrganizerFormResponse: vi.fn(),
  saveOrganizerFormResponseDraft: vi.fn(), submitOrganizerFormResponse: vi.fn(),
  listParticipantFormActivity: vi.fn(), watchPublicFormAuthState: vi.fn(),
  findOrganizerFormPayment: vi.fn(),
}));
vi.mock("../../../shared/firebase/firebase", () => ({...formApi,
  beginPublicEventPhoneVerification: vi.fn(), completePublicFormEmailSignIn: vi.fn(),
  createOrganizerFormAssetIntent: vi.fn(), finalizeOrganizerFormAsset: vi.fn(),
  promoteFormCommunicationIntent: vi.fn(), sendPublicFormEmailSignInLink: vi.fn(),
  uploadOrganizerFormAsset: vi.fn(), withdrawOrganizerFormResponse: vi.fn(),
  getOrganizerFormPayment: vi.fn(), prepareOrganizerFormPayment: vi.fn(),
}));
import {PublicFormPage} from "./PublicFormPage";
import {brand} from "@catch/brand";

afterEach(() => { cleanup(); vi.unstubAllEnvs(); });

const cities = ["Mumbai", "Bangalore", "Hyderabad", "Ahmedabad", "Dubai"];
const city = {
  questionId: "city", label: "Event city", kind: "singleChoice", required: true,
  options: cities.map((value) => ({optionId: value, value, label: value})),
  validation: {},
} as PublicFormQuestion;

function renderForm(question = city, answer?: string,
  cityOptions?: Array<{marketId: string; cityId: string; label: string;
    regionName: string; countryIsoCode: string}>) {
  const updateAnswer = vi.fn();
  const blurQuestion = vi.fn();
  const section = {title: "Your city", questions: [question]};
  usePublicFormController.mockReturnValue({
    stage: "form", form: {organizer: {name: "Neemwood Run Club"}, cityOptions, definition: {
      title: "RSVP Escape — demo", appearance: {preset: "editorial"},
      sections: [section],
    }}, activeSection: section, visibleSections: [section], sectionIndex: 0,
    answers: {city: answer}, errors: {}, uploads: {}, updateAnswer,
    blurQuestion,
    status: {message: "", tone: ""},
  });
  render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
  return Object.assign(updateAnswer, {blurQuestion});
}

describe("public form choices", () => {
  it("uses canonical market ids for reusable Catch city answers", () => {
    const change = renderForm({...city, kind: "shortText", options: [],
      canonicalFieldId: "city", answerDestination: "catchProfile",
      label: "Where do you live?"}, "in-mh-mumbai", [{
      marketId: "in-mh-mumbai", cityId: "in-mh-mumbai", label: "Mumbai",
      regionName: "Maharashtra", countryIsoCode: "IN",
    }]);
    const select = screen.getByRole("combobox", {name: "Where do you live?"});
    expect((select as HTMLSelectElement).value).toBe("in-mh-mumbai");
    expect(screen.getByRole("option", {name: "Mumbai, Maharashtra"})).toBeTruthy();
    fireEvent.change(select, {target: {value: "in-mh-mumbai"}});
    expect(change).toHaveBeenCalledWith("city", "in-mh-mumbai");
  });
  it("reads a phone answer in the site's country, its dialling code in the field's chip", () => {
    const change = renderForm({...city, label: "Phone number", kind: "phone",
      options: [], canonicalFieldId: null}, "+919876543210");
    const number = screen.getByRole("textbox", {name: "Phone number"}) as HTMLInputElement;
    expect(screen.getByRole("button", {name: "Country code: India +91"})).toBeTruthy();
    expect(number.value).toBe("9876543210");
    fireEvent.change(number, {target: {value: "9876543211"}});
    expect(change).toHaveBeenCalledWith("city", "+91 9876543211");
  });

  it("puts phone verification within the first page without duplicating the phone field", () => {
    const updateAnswer = vi.fn();
    const setPhoneNumber = vi.fn();
    const question = {...city, questionId: "mobile", label: "Mobile number",
      kind: "phone", options: [], canonicalFieldId: "phoneNumber"} as PublicFormQuestion;
    const section = {sectionId: "details", title: "Your details", questions: [question]};
    usePublicFormController.mockReturnValue({
      stage: "form", form: {organizer: {name: "Neemwood Run Club"}, definition: {
        title: "RSVP Escape", appearance: {preset: "editorial"},
        identityPolicy: "phoneVerified", sections: [section],
      }}, activeSection: section, visibleSections: [section], sectionIndex: 0,
      answers: {}, errors: {mobile: "Mobile number is required."}, uploads: {}, updateAnswer,
      blurQuestion: vi.fn(), setPhoneNumber, phoneNumber: "",
      verifiedPhone: null, verificationStep: "phone", pending: false,
      recaptchaContainerId: "test-recaptcha", status: {message: "", tone: ""},
    });
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    expect(screen.getAllByRole("textbox", {name: "Mobile number"})).toHaveLength(1);
    expect(screen.getByRole("alert").textContent).toBe("Mobile number is required.");
    expect(screen.getByRole("button", {name: "Send code"})).toBeTruthy();
    fireEvent.change(screen.getByRole("textbox", {name: "Mobile number"}),
      {target: {value: "9876543210"}});
    expect(setPhoneNumber).toHaveBeenCalledWith("+91 9876543210");
    expect(updateAnswer).toHaveBeenCalledWith("mobile", "+91 9876543210");
  });

  it("requests validation when a field loses focus", () => {
    const change = renderForm(city);
    fireEvent.blur(screen.getByRole("combobox", {name: "Event city"}));
    expect(change.blurQuestion).toHaveBeenCalledWith("city");
  });
  it("renders all five cities in an accessible dropdown and preserves values", () => {
    const change = renderForm(city, "Mumbai");
    const select = screen.getByRole("combobox", {name: "Event city"});
    expect((select as HTMLSelectElement).value).toBe("Mumbai");
    expect(screen.getAllByRole("option")).toHaveLength(6);
    fireEvent.change(select, {target: {value: "Dubai"}});
    expect(change).toHaveBeenCalledWith("city", "Dubai");
    fireEvent.change(select, {target: {value: ""}});
    expect(change).toHaveBeenLastCalledWith("city", null);
  });

  it("keeps short choices in view", () => {
    renderForm({...city, options: city.options.slice(0, 2)});
    expect(screen.queryByRole("combobox")).toBeNull();
    expect(screen.getByRole("radio", {name: "Mumbai"})).not.toBeNull();
  });

  it("says optional only where another question must be answered", () => {
    renderForm({...city, required: false});
    expect(screen.queryByText("optional")).toBeNull();
    expect((screen.getByRole("combobox") as HTMLSelectElement).required).toBe(false);
    cleanup();
    const form = usePublicFormController.mock.results.at(-1)!.value;
    const questions = [{...city, required: false}, {...city, questionId: "other", label: "Other city"}];
    const section = {title: "Your city", questions};
    usePublicFormController.mockReturnValue({...form, activeSection: section, visibleSections: [section],
      form: {...form.form, definition: {...form.form.definition, sections: [section]}}});
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    expect(screen.getAllByText("optional")).toHaveLength(1);
    expect(screen.queryByText("required")).toBeNull();
  });

  it("says by the file question what it takes and why the last file failed", () => {
    const photo = {...city, questionId: "photo", label: "Photo", kind: "file", options: [],
      validation: {allowedMimeTypes: ["image/png"], maxFileCount: 2, maxFileSizeBytes: 5 * 1024 * 1024}} as unknown as PublicFormQuestion;
    renderForm(photo);
    expect(screen.getByText("Up to 2 files: PNG, up to 5 MB each")).not.toBeNull();
    cleanup();
    const removeUpload = vi.fn();
    const form = usePublicFormController.mock.results.at(-1)!.value;
    usePublicFormController.mockReturnValue({...form, answers: {photo: ["asset-1"]}, removeUpload,
      uploads: {photo: {status: "error", label: "That file is too large. Choose one up to 5 MB."}}});
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    expect(screen.getByRole("alert").textContent).toBe("That file is too large. Choose one up to 5 MB.");
    expect(screen.getByText("Your earlier upload is still attached.")).not.toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Remove upload"}));
    expect(removeUpload).toHaveBeenCalledWith("photo");
  });

  it("keeps legacy canonical mappings organizer-only", () => {
    renderForm({...city, canonicalFieldId: "city"});
    expect(screen.getByText(`Your answers go to the organizer named above and their team. ${brand.name} stores them. Other organizers can’t see them.`)).not.toBeNull();
    expect(screen.queryByText(/Saved privately until you claim/u)).toBeNull();
  });

  it("explains profile preparation and the claim-and-share boundary", () => {
    renderForm({...city, answerDestination: "catchProfile"});
    expect(screen.getByText(`${brand.name} profile field. Saved privately`, {exact: false})).not.toBeNull();
    expect(screen.getByText(/Other users can see only the fields you choose/u)).not.toBeNull();
    expect(screen.queryByText(`Your answers go to the organizer named above and their team. ${brand.name} stores them. Other organizers can’t see them.`)).toBeNull();
  });

  it("distinguishes organizer cards from the core profile", () => {
    renderForm({...city, answerDestination: "organizerCard"});
    expect(screen.getByText(/Organizer card field\. Private to you and this organizer/u)).not.toBeNull();
    expect(screen.queryByText(`${brand.name} profile field.`, {exact: false})).toBeNull();
  });
});

describe("embedded public form resize", () => {
  it("sends dimensions only as the form grows and shrinks", () => {
    const postMessage = vi.fn();
    const originalParent = window.parent;
    const originalReferrer = Object.getOwnPropertyDescriptor(document, "referrer");
    const originalResizeObserver = globalThis.ResizeObserver;
    const originalRect = HTMLElement.prototype.getBoundingClientRect;
    let notify: (() => void) | undefined;
    let height = 780;
    try {
      Object.defineProperty(window, "parent", {value: {postMessage}, configurable: true});
      Object.defineProperty(document, "referrer", {value: "https://client.example/apply",
        configurable: true});
      window.history.replaceState({}, "", "/f/public-form-1/?embed=1&embedId=frame_1");
      globalThis.ResizeObserver = class {
        constructor(callback: ResizeObserverCallback) { notify = () => callback([], this); }
        observe() {}
        disconnect() {}
        unobserve() {}
      };
      HTMLElement.prototype.getBoundingClientRect = () => ({height} as DOMRect);
      usePublicFormController.mockReturnValue({embed: true, stage: "loading",
        form: null, status: {message: "", tone: ""}});
      render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
      expect(postMessage).toHaveBeenCalledWith({
        type: "catch:form:resize", version: 1, embedId: "frame_1", height: 780,
      }, "https://client.example");
      height = 420;
      notify?.();
      expect(postMessage).toHaveBeenLastCalledWith({
        type: "catch:form:resize", version: 1, embedId: "frame_1", height: 420,
      }, "https://client.example");
      expect(JSON.stringify(postMessage.mock.calls)).not.toMatch(/answer|draftToken|sourceToken/u);
    } finally {
      Object.defineProperty(window, "parent", {value: originalParent, configurable: true});
      if (originalReferrer) Object.defineProperty(document, "referrer", originalReferrer);
      globalThis.ResizeObserver = originalResizeObserver;
      HTMLElement.prototype.getBoundingClientRect = originalRect;
      window.history.replaceState({}, "", "/");
    }
  });
});

describe("public form that can't go on", () => {
  const form = {organizer: {name: "Neemwood Run Club"}, availabilityMessage: "We're full, see you next month",
    definition: {title: "Join the Sunday run", sections: [], appearance: {preset: "minimal"}}};

  it("says the answers weren't sent, in the organizer's words, and leads back to them", () => {
    const backToAnswers = vi.fn();
    const retryClosed = vi.fn();
    usePublicFormController.mockReturnValue({stage: "notSent", form, hasDraft: true, backToAnswers, retryClosed,
      status: {message: "", tone: ""}});
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    expect(screen.getByRole("heading", {name: "Your answers weren’t sent"})).not.toBeNull();
    expect(screen.getByText("We're full, see you next month")).not.toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Back to your answers"}));
    expect(backToAnswers).toHaveBeenCalledOnce();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(retryClosed).toHaveBeenCalledOnce();
  });

  it("offers another try when the form didn't load, and blames nobody", () => {
    const retryLoading = vi.fn();
    usePublicFormController.mockReturnValue({stage: "unavailable", blocked: "load", form: null, retryLoading,
      status: {message: "Something went wrong. Please try again.", tone: "is-error"}});
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    expect(screen.getByRole("heading", {name: "This form didn’t load"})).not.toBeNull();
    expect(screen.queryByText(/organizer may have/u)).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Try again"}));
    expect(retryLoading).toHaveBeenCalledOnce();
  });

  it("says that a crowded form opens by itself, and that no payment was found", () => {
    usePublicFormController.mockReturnValue({stage: "unavailable", blocked: "busy", form: null, retryLoading: vi.fn(),
      status: {message: publicFormsCopy.paymentRecoveryEmpty, tone: ""}});
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    expect(screen.getByRole("heading", {name: "Many people are opening this form"})).not.toBeNull();
    expect(screen.getByText(publicFormsCopy.paymentRecoveryEmpty)).not.toBeNull();
    expect(screen.getByRole("button", {name: "Try again"})).not.toBeNull();
  });
});

describe("public form review", () => {
  it("lets nothing change while it is being sent", () => {
    const section = {title: "Details", questions: [{...city, usedForGrouping: true, canonicalFieldId: null,
      privacyClass: "organizerCustom"}]};
    usePublicFormController.mockReturnValue({stage: "review", pending: true,
      form: {organizer: {name: "Neemwood Run Club"}, messagingOffer: {termsVersion: "form-whatsapp-v1",
        organizerWhatsapp: "Organizer WhatsApp"}, definition: {sections: [section], payment: null,
        consent: {consentCopy: "Share my answers", retentionCopy: "Kept"}}},
      visibleSections: [section], answers: {}, uploads: {}, consentAccepted: true,
      messagingChoices: {organizerWhatsapp: true}, groupingChoices: {optedOut: false, allowedQuestionIds: []},
      status: {message: "", tone: ""}});
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    const boxes = screen.getAllByRole("checkbox") as HTMLInputElement[];
    expect(boxes).toHaveLength(3);
    // A locked box that is ticked can still be reached and read out.
    for (const box of boxes) {
      const ticked = box.checked;
      expect(box.getAttribute("aria-disabled")).toBe("true");
      fireEvent.click(box);
      expect(box.checked).toBe(ticked);
    }
    expect((screen.getByRole("button", {name: "Back"}) as HTMLButtonElement).disabled).toBe(true);
  });
});

describe("public form payment", () => {
  it("offers recovery on a closed form without implying a new submission", () => {
    const recoverPayment = vi.fn();
    usePublicFormController.mockReturnValue({stage: "unavailable",
      form: {organizer: {name: "RSVP"}, definition: {sections: [],
        appearance: {preset: "minimal"}}}, status: {message: "", tone: ""}, recoverPayment});
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    fireEvent.click(screen.getByRole("button", {name: "Check an existing payment"}));
    expect(recoverPayment).toHaveBeenCalledOnce();
    expect(screen.queryByRole("button", {name: /Pay ₹/u})).toBeNull();
  });

  it("recovery requests the original phone even after the form changed to anonymous", () => {
    usePublicFormController.mockReturnValue({stage: "identity", recoveringPayment: true,
      form: {organizer: {name: "RSVP"}, definition: {sections: [], identityPolicy: "anonymous",
        appearance: {preset: "minimal"}}}, status: {message: "", tone: ""}, phoneNumber: "",
      setPhoneNumber: vi.fn(), handlePhoneSubmit: vi.fn()});
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    expect(screen.getByRole("heading", {name: "Find your payment"})).not.toBeNull();
    expect(screen.getByRole("textbox", {name: "Mobile number"})).not.toBeNull();
    expect(screen.getByText(/This does not start another payment/u)).not.toBeNull();
  });
  function renderPayment(status: string, checkout = true) {
    const pay = vi.fn(() => new Promise<void>(() => {}));
    const refresh = vi.fn(async () => {});
    const controller = {stage: "payment",
      form: {organizer: {name: "RSVP"}, definition: {sections: [],
        appearance: {preset: "minimal"}, payment: {amountPaise: 20000, currency: "INR",
          refundPolicy: "Refunded if cancelled"}}},
      status: {message: "", tone: ""}, pending: false,
      payments: {pay, refresh, pending: false, status: {message: "", tone: ""},
        payment: {status, checkout: checkout ? {} : null, mode: "test",
          amountPaise: 20000, currency: "INR", refundPolicy: "Refunded if cancelled"}},
    };
    usePublicFormController.mockReturnValue(controller);
    const {rerender} = render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    const work = () => {
      usePublicFormController.mockReturnValue({...controller, payments: {...controller.payments, pending: true}});
      rerender(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    };
    return {pay, refresh, work};
  }

  it("shows the fee, refund policy and admission boundary before checkout", () => {
    const {pay} = renderPayment("checkoutReady");
    expect(screen.getByText("Refunded if cancelled")).not.toBeNull();
    expect(screen.getByText(/Payment does not guarantee acceptance/u)).not.toBeNull();
    expect(screen.getByText(/Test checkout/u)).not.toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Pay ₹200 and submit"}));
    expect(pay).toHaveBeenCalledWith("RSVP");
  });

  it("shows the work only on the payment button that was pressed", () => {
    const {refresh, work} = renderPayment("checkoutReady");
    fireEvent.click(screen.getByRole("button", {name: "Pay ₹200 and submit"}));
    work();
    expect(screen.getAllByRole("button", {name: "Checking payment"})).toHaveLength(1);
    fireEvent.click(screen.getByRole("button", {name: "Check payment status"}));
    expect(refresh).not.toHaveBeenCalled();
  });

  it("withholds payment and completion controls while verification is uncertain", () => {
    const {refresh} = renderPayment("orderUnknown", false);
    expect(screen.queryByRole("button", {name: /Pay ₹/u})).toBeNull();
    expect(screen.queryByText("Response received")).toBeNull();
    expect(screen.queryByRole("button", {name: "Start a new response"})).toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Check payment status"}));
    expect(refresh).toHaveBeenCalledOnce();
  });
});

describe("review messaging choices", () => {
  it("shows two independent unchecked optional controls using the server's copy", () => {
    const updateMessagingChoice = vi.fn();
    usePublicFormController.mockReturnValue({stage: "review", answers: {},
      form: {organizer: {name: "RSVP"}, messagingOffer: {
        termsVersion: "form-whatsapp-v1", organizerWhatsapp: "From RSVP on WhatsApp (optional)",
        catchWhatsapp: "From Catch on WhatsApp (optional)",
      }, definition: {title: "Application", appearance: {preset: "minimal"}, sections: [],
        consent: {retentionCopy: "Keep until withdrawal", consentCopy: "Share answers"}}},
      visibleSections: [], consentAccepted: true,
      messagingChoices: {organizerWhatsapp: false, catchWhatsapp: false},
      updateMessagingChoice, status: {message: "", tone: ""}, pending: false,
    });
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    for (const name of ["From RSVP on WhatsApp (optional)", "From Catch on WhatsApp (optional)"]) {
      const input = screen.getByRole("checkbox", {name}) as HTMLInputElement;
      expect(input.checked).toBe(false);
      expect(input.required).toBe(false);
    }
    fireEvent.click(screen.getByRole("checkbox", {name: "From Catch on WhatsApp (optional)"}));
    expect(updateMessagingChoice).toHaveBeenCalledWith("catchWhatsapp", true);
    expect(screen.getByText(/These choices do not affect your application or payment/u)).not.toBeNull();
  });

  it("keeps all three v2 purposes separate and optional", () => {
    const updateMessagingChoice = vi.fn();
    usePublicFormController.mockReturnValue({stage: "review", answers: {},
      form: {organizer: {name: "RSVP"}, messagingOffer: {
        termsVersion: "form-whatsapp-v2", organizerWhatsapp: null,
        catchWhatsapp: null, organizerOperationsWhatsapp: "Application updates",
        organizerMarketingWhatsapp: "Organizer future events",
        catchMarketingWhatsapp: "Catch future experiences",
      }, definition: {title: "Application", appearance: {preset: "minimal"},
        sections: [], consent: {retentionCopy: "Keep until withdrawal",
          consentCopy: "Share answers"}}},
      visibleSections: [], consentAccepted: true,
      messagingChoices: {organizerOperationsWhatsapp: false,
        organizerMarketingWhatsapp: false, catchMarketingWhatsapp: false},
      messagingEndpointAvailable: true, updateMessagingChoice,
      status: {message: "", tone: ""}, pending: false,
    });
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    for (const name of ["Application updates", "Organizer future events",
      "Catch future experiences"]) {
      const checkbox = screen.getByRole("checkbox", {name}) as HTMLInputElement;
      expect(checkbox.checked).toBe(false);
      expect(checkbox.required).toBe(false);
    }
    fireEvent.click(screen.getByRole("checkbox", {name: "Application updates"}));
    expect(updateMessagingChoice).toHaveBeenCalledWith(
      "organizerOperationsWhatsapp", true);
    expect(screen.getByText(/only after you verify the same mobile number/u))
      .not.toBeNull();
  });

  it("explains and disables v2 choices when no WhatsApp number is captured", () => {
    usePublicFormController.mockReturnValue({stage: "review", answers: {},
      form: {organizer: {name: "RSVP"}, messagingOffer: {
        termsVersion: "form-whatsapp-v2", organizerOperationsWhatsapp: "Application updates",
      }, definition: {title: "Application", appearance: {preset: "minimal"},
        sections: [], consent: {retentionCopy: "Keep until withdrawal",
          consentCopy: "Share answers"}}},
      visibleSections: [], consentAccepted: true,
      messagingChoices: {organizerOperationsWhatsapp: false},
      messagingEndpointAvailable: false, status: {message: "", tone: ""},
      pending: false,
    });
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    expect((screen.getByRole("checkbox", {name: "Application updates"}) as
      HTMLInputElement).disabled).toBe(true);
    expect(screen.getByText(/leave these boxes unchecked/u)).not.toBeNull();
    expect(screen.getByRole("button", {name: publicFormsCopy.submit})).not.toBeNull();
  });
});

describe("profile review after submission", () => {
  function complete(profileReviewAvailable?: boolean, paymentStatus?: string) {
    vi.stubEnv("VITE_FIREBASE_PROJECT_ID", "catch-dating-app-64e51");
    usePublicFormController.mockReturnValue({stage: "complete",
      form: {organizer: {name: "RSVP"}, definition: {
        appearance: {preset: "minimal"}, sections: [],
      }}, pending: false, status: {message: "", tone: ""},
      receipt: {responseId: "response-id", profileReviewAvailable,
        completion: {title: "Received", message: "Thank you",
          actionUrl: "https://example.test/next", actionLabel: "Organizer next step"}},
      withdraw: vi.fn(),
      payments: paymentStatus ? {payment: {status: paymentStatus}} : undefined,
    });
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
  }
  it("does not claim an existing response disappeared after a refund", () => {
    complete(false, "refunded");
    expect(screen.getByText(/Your payment was refunded\. Your response is still submitted/u)).not.toBeNull();
    expect(screen.queryByText(/No response was submitted/u)).toBeNull();
  });
  it("offers owned review alongside the organizer action and withdrawal", () => {
    complete(true);
    expect(screen.getByRole("link", {name: `Review my profile in ${brand.name}`})
      .getAttribute("href")).toBe(`${brand.web.appOrigin}/#/you/forms/response-id`);
    expect(screen.getByText(/same verified phone number/u)).not.toBeNull();
    expect(screen.getByRole("link", {name: "Organizer next step"})).not.toBeNull();
    expect(screen.getByRole("button", {name: "Withdraw response"})).not.toBeNull();
  });
  it.each([false, undefined])("does not offer a claim for a missing proposal: %s", (available) => {
    complete(available);
    expect(screen.queryByRole("link", {name: `Review my profile in ${brand.name}`})).toBeNull();
  });
});

it("offers same-number verification for a submitted v2 choice", () => {
  const startConsentPromotion = vi.fn();
  usePublicFormController.mockReturnValue({stage: "complete",
    form: {organizer: {name: "RSVP"}, messagingOffer: {
      termsVersion: "form-whatsapp-v2"}, definition: {
      appearance: {preset: "minimal"}, sections: [],
    }}, pending: false, pendingConsentResponseId: "response-id",
    status: {message: "", tone: ""},
    receipt: {responseId: "response-id", completion: {
      title: "Received", message: "Thank you"}},
    startConsentPromotion, withdraw: vi.fn(),
  });
  render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
  fireEvent.click(screen.getByRole("button", {
    name: "Verify number for WhatsApp choices"}));
  expect(startConsentPromotion).toHaveBeenCalledOnce();
});

it("does not prompt verification for unchecked or already promoted choices",
  () => {
    usePublicFormController.mockReturnValue({stage: "complete",
      form: {organizer: {name: "RSVP"}, messagingOffer: {
        termsVersion: "form-whatsapp-v2"}, definition: {
        appearance: {preset: "minimal"}, sections: [],
      }}, pending: false, pendingConsentResponseId: null,
      status: {message: "", tone: ""}, receipt: {
        responseId: "response-id", completion: {
          title: "Received", message: "Thank you"}},
      withdraw: vi.fn(),
    });
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    expect(screen.queryByRole("button", {
      name: "Verify number for WhatsApp choices"})).toBeNull();
  });

describe("previous-response chooser states", () => {
  function chooser(overrides: Record<string, unknown> = {}) {
    const section = {sectionId: "details", title: "Details", questions: [city]};
    usePublicFormController.mockReturnValue({
      stage: "form", form: {organizer: {name: "Demo organizer"}, definition: {
        title: "Application", appearance: {preset: "minimal"}, sections: [section],
      }}, activeSection: section, sectionIndex: 0, visibleSections: [section],
      answers: {}, errors: {}, uploads: {}, status: {message: "", tone: ""},
      canReuseAnswers: true, reuseOpen: true, reuseSources: [], reuseSourceId: "",
      reusePreview: null, reuseSelectedIds: [], reusePending: false,
      reuseStatus: {message: "", tone: ""}, pending: false,
      reuseActivity: {isFetching: false, isPending: false, isError: false,
        hasNextPage: false}, ...overrides,
    });
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
  }
  it("keeps an empty scanned page navigable when the account cursor continues", () => {
    const fetchNextPage = vi.fn();
    chooser({reuseActivity: {isPending: false, isFetching: false,
      isError: false, hasNextPage: true, fetchNextPage}});
    expect(screen.getByText(/responses checked so far/u)).not.toBeNull();
    fireEvent.click(screen.getByRole("button", {name: "Show more previous responses"}));
    expect(fetchNextPage).toHaveBeenCalledOnce();
    expect(screen.queryByRole("button", {name: "Use selected answers"})).toBeNull();
  });
  it("offers a retry for a failed metadata read without blocking manual questions", () => {
    const refetch = vi.fn();
    chooser({reuseActivity: {isPending: false, isFetching: false,
      isError: true, hasNextPage: false, refetch}});
    fireEvent.click(screen.getByRole("button", {name: "Try checking again"}));
    expect(refetch).toHaveBeenCalledOnce();
    expect(screen.getAllByText("Event city").length).toBeGreaterThan(0);
    expect(screen.getByRole("button", {name: "Review answers"})).not.toBeNull();
  });
  it("does not present account-owned reuse controls without current access", () => {
    chooser({canReuseAnswers: false});
    expect(screen.queryByText("Review previous answers")).toBeNull();
    expect(screen.getByRole("button", {name: "Review answers"})).not.toBeNull();
  });
});

const displayQuestion = {...city, validation: {
  minLength: null, maxLength: null, minNumber: null, maxNumber: null,
  earliestDate: null, latestDate: null, minSelections: null, maxSelections: null,
  maxFileCount: null, maxFileSizeBytes: null, allowedMimeTypes: [],
  patternPreset: null, customError: null,
}};
const canonicalCity = {...displayQuestion, questionId: "home", label: "Home city",
  kind: "shortText", options: [], canonicalFieldId: "city",
  answerDestination: "catchProfile"} as PublicFormQuestion;
const cityMetadata = [
  {marketId: "in-mh-mumbai", cityId: "city-mumbai", label: "Mumbai",
    regionName: "Maharashtra", countryIsoCode: "IN"},
  {marketId: "in-ka-bengaluru", cityId: "city-bengaluru", label: "Bengaluru",
    regionName: "Karnataka", countryIsoCode: "IN"},
];
const pace = {...displayQuestion, questionId: "pace", label: "Running pace", required: false,
  prefillPolicy: "participantReviewRequired", options: [
    {optionId: "easy-option", value: "pace_easy", label: "Relaxed"},
    {optionId: "fast-option", value: "pace_fast", label: "Brisk"},
  ]} as PublicFormQuestion;
const interests = {...pace, questionId: "interests", label: "Activities",
  kind: "multiChoice", options: [
    {optionId: "walk-option", value: "walk_id", label: "Walks"},
    {optionId: "quiz-option", value: "quiz_id", label: "Quiz nights"},
    {optionId: "cycle-option", value: "cycle_id", label: "Cycling"},
  ]} as PublicFormQuestion;
const organizerCity = {...pace, questionId: "destination", label: "Event city",
  canonicalFieldId: null, options: [
    {optionId: "pune-option", value: "destination_pune", label: "Pune"},
    {optionId: "delhi-option", value: "destination_delhi", label: "New Delhi"},
  ]} as PublicFormQuestion;
const note = {...pace, questionId: "note", label: "Your note", kind: "longText",
  options: []} as PublicFormQuestion;
const displaySection = {sectionId: "details", title: "Your details",
  questions: [canonicalCity, organizerCity, pace, interests, note]};
const displayForm = {
  publicFormId: "display-form", formId: "form-1", versionId: "version-1",
  availabilityStatus: "active", cityOptions: cityMetadata,
  organizer: {organizerId: "organizer-1", name: "Demo organizer"},
  definition: {title: "Application", identityPolicy: "emailVerified",
    appearance: {preset: "minimal"}, sections: [displaySection], logicRules: [],
    consent: {consentCopy: "Share my answers", retentionCopy: "Keep until withdrawal"}},
  messagingOffer: {termsVersion: "form-whatsapp-v1",
    organizerWhatsapp: "Organizer WhatsApp (optional)", catchWhatsapp: "Catch WhatsApp (optional)"},
};
const previousResponse = {sourceKind: "formResponse", sourceId: "previous-1",
  organizerId: "organizer-1", formId: "form-1", versionId: "previous-version",
  submittedAtMillis: 1000};

function reviewAnswer(label: string) {
  const term = screen.getByText(label, {selector: "dt"});
  return term.nextElementSibling?.textContent;
}

function expectUncheckedMessaging() {
  for (const name of ["Organizer WhatsApp (optional)", "Catch WhatsApp (optional)"]) {
    const checkbox = screen.getByRole("checkbox", {name}) as HTMLInputElement;
    expect(checkbox.checked).toBe(false);
    expect(checkbox.required).toBe(false);
  }
}

describe("question-aware review and reuse displays", () => {
  beforeEach(async () => {
    const actual = await vi.importActual<typeof import("../controllers/usePublicFormController")>(
      "../controllers/usePublicFormController");
    usePublicFormController.mockImplementation(actual.usePublicFormController);
    window.localStorage.clear();
    window.sessionStorage.clear();
    formApi.getPublicOrganizerForm.mockResolvedValue(displayForm);
    formApi.watchPublicFormAuthState.mockImplementation((listener) => {
      listener({uid: "person-1"});
      return vi.fn();
    });
    formApi.findOrganizerFormPayment.mockResolvedValue({payment: null});
    formApi.beginOrganizerFormResponse.mockResolvedValue({
      draftId: "draft-1", draftToken: null, revision: 1, form: displayForm,
      answers: {}, consentAccepted: false, expiresAtMillis: 100000,
    });
    formApi.saveOrganizerFormResponseDraft.mockResolvedValue({revision: 2,
      expiresAtMillis: 200000});
    formApi.submitOrganizerFormResponse.mockResolvedValue({responseId: "response-1",
      formId: "form-1", versionId: "version-1", status: "submitted",
      completion: {title: "Received", message: "Thank you"}});
    formApi.listParticipantFormActivity.mockResolvedValue({items: [previousResponse],
      nextCursor: null});
  });

  async function load() {
    const client = new QueryClient({defaultOptions: {
      queries: {retry: false}, mutations: {retry: false},
    }});
    render(<QueryClientProvider client={client}>
      <MemoryRouter initialEntries={["/f/display-form/"]}>
        <Routes><Route path="/f/:publicFormId/" element={<PublicFormPage />} /></Routes>
      </MemoryRouter>
    </QueryClientProvider>);
    await waitFor(() => expect(formApi.beginOrganizerFormResponse).toHaveBeenCalledOnce());
    await screen.findByRole("button", {name: "Use answers from a previous response"});
  }

  async function review() {
    fireEvent.click(screen.getByRole("button", {name: "Review answers"}));
    await screen.findByRole("heading", {name: publicFormsCopy.reviewTitle});
  }

  it("saves the guest's grouping choices only when the form tells them", async () => {
    await load();
    fireEvent.change(screen.getByRole("combobox", {name: "Home city"}),
      {target: {value: "in-mh-mumbai"}});
    fireEvent.click(screen.getByRole("radio", {name: "Relaxed"}));
    fireEvent.click(screen.getByRole("button", {name: "Walks"}));
    fireEvent.change(screen.getByRole("textbox", {name: "Your note"}), {target: {value: "Note"}});
    await review();
    expect(formApi.saveOrganizerFormResponseDraft.mock.lastCall![0])
      .not.toHaveProperty("groupingChoices");
    cleanup();
    formApi.beginOrganizerFormResponse.mockClear();
    const telling = structuredClone(displayForm) as unknown as {
      definition: {sections: Array<{questions: PublicFormQuestion[]}>}};
    for (const question of telling.definition.sections.flatMap((section) => section.questions)) {
      if (question.questionId !== "pace") continue;
      Object.assign(question, {usedForGrouping: true, canonicalFieldId: null,
        privacyClass: "organizerCustom"});
    }
    formApi.getPublicOrganizerForm.mockResolvedValue(telling);
    formApi.beginOrganizerFormResponse.mockResolvedValue({
      draftId: "draft-1", draftToken: null, revision: 1, form: telling,
      answers: {}, consentAccepted: false, expiresAtMillis: 100000,
    });
    await load();
    expect(screen.getAllByText("Used to form groups")).toHaveLength(1);
    fireEvent.change(screen.getByRole("combobox", {name: "Home city"}),
      {target: {value: "in-mh-mumbai"}});
    fireEvent.click(screen.getByRole("radio", {name: "Relaxed"}));
    fireEvent.click(screen.getByRole("button", {name: "Walks"}));
    fireEvent.change(screen.getByRole("textbox", {name: "Your note"}), {target: {value: "Note"}});
    await review();
    expect(formApi.saveOrganizerFormResponseDraft).toHaveBeenLastCalledWith(
      expect.objectContaining({groupingChoices: {optedOut: false, allowedQuestionIds: []}}));
    fireEvent.click(screen.getByRole("checkbox", {name: "Don’t use my answers to form groups"}));
    fireEvent.click(screen.getByRole("checkbox", {name: "Share my answers"}));
    fireEvent.click(screen.getByRole("button", {name: publicFormsCopy.submit}));
    await screen.findByRole("heading", {name: "Received"});
    expect(formApi.saveOrganizerFormResponseDraft).toHaveBeenLastCalledWith(
      expect.objectContaining({groupingChoices: {optedOut: true, allowedQuestionIds: []}}));
  });

  it("says when a question takes several answers", async () => {
    await load();
    const hint = screen.getByText("Choose all that apply");
    expect(hint.closest("[role='group']")?.textContent).toContain("Activities");
  });

  it("keeps corrected edit/Review/Back values serialized as ids with fresh consent", async () => {
    await load();
    fireEvent.change(screen.getByRole("combobox", {name: "Home city"}),
      {target: {value: "in-mh-mumbai"}});
    fireEvent.click(screen.getByRole("radio", {name: "Relaxed"}));
    fireEvent.click(screen.getByRole("button", {name: "Walks"}));
    fireEvent.click(screen.getByRole("button", {name: "Quiz nights"}));
    fireEvent.change(screen.getByRole("textbox", {name: "Your note"}),
      {target: {value: "My manual answer"}});
    await review();
    expect(reviewAnswer("Home city")).toBe("Mumbai, Maharashtra");
    expect(reviewAnswer("Running pace")).toBe("Relaxed");
    expect(reviewAnswer("Activities")).toBe("Walks, Quiz nights");
    expect(reviewAnswer("Your note")).toBe("My manual answer");
    expectUncheckedMessaging();
    expect(formApi.saveOrganizerFormResponseDraft).toHaveBeenLastCalledWith(
      expect.objectContaining({answers: {home: "in-mh-mumbai", pace: "pace_easy",
        interests: ["walk_id", "quiz_id"], note: "My manual answer"},
      consentAccepted: false}));

    fireEvent.click(screen.getByRole("button", {name: "Back"}));
    expect((screen.getByRole("combobox", {name: "Home city"}) as HTMLSelectElement).value)
      .toBe("in-mh-mumbai");
    fireEvent.change(screen.getByRole("combobox", {name: "Home city"}),
      {target: {value: "in-ka-bengaluru"}});
    fireEvent.click(screen.getByRole("radio", {name: "Brisk"}));
    fireEvent.click(screen.getByRole("button", {name: "Quiz nights"}));
    fireEvent.click(screen.getByRole("button", {name: "Cycling"}));
    await review();
    expect(reviewAnswer("Home city")).toBe("Bengaluru, Karnataka");
    expect(reviewAnswer("Running pace")).toBe("Brisk");
    expect(reviewAnswer("Activities")).toBe("Walks, Cycling");
    expectUncheckedMessaging();
    fireEvent.click(screen.getByRole("checkbox", {name: "Share my answers"}));
    fireEvent.click(screen.getByRole("button", {name: publicFormsCopy.submit}));
    await screen.findByRole("heading", {name: "Received"});
    expect(formApi.saveOrganizerFormResponseDraft).toHaveBeenLastCalledWith(
      expect.objectContaining({answers: {home: "in-ka-bengaluru", pace: "pace_fast",
        interests: ["walk_id", "cycle_id"], note: "My manual answer"},
      consentAccepted: true, messagingChoices: {termsVersion: "form-whatsapp-v1",
        organizerWhatsapp: false, catchWhatsapp: false}}));
    expect(formApi.submitOrganizerFormResponse).toHaveBeenCalledWith(
      expect.objectContaining({draftId: "draft-1", expectedRevision: 2}));
  });

  it("previews current labels then applies stored ids without replacing manual text or consent", async () => {
    await load();
    fireEvent.change(screen.getByRole("combobox", {name: "Home city"}),
      {target: {value: "in-mh-mumbai"}});
    fireEvent.change(screen.getByRole("textbox", {name: "Your note"}),
      {target: {value: "Keep my manual answer"}});
    fireEvent.click(screen.getByRole("button", {name: "Use answers from a previous response"}));
    fireEvent.change(await screen.findByRole("combobox", {name: "Previous response"}),
      {target: {value: "previous-1"}});
    formApi.beginOrganizerFormResponse.mockResolvedValueOnce({
      draftId: "draft-1", draftToken: null, revision: 1, form: displayForm,
      prefillSuggestions: {destination: "destination_pune", pace: "pace_easy",
        interests: ["walk_id", "quiz_id"], note: "Old manual text"},
      prefillSource: {responseId: "previous-1", versionId: "previous-version",
        submittedAtMillis: 1000},
    });
    fireEvent.click(screen.getByRole("button", {name: "Review this response"}));
    const previewCity = await screen.findByRole("checkbox", {name: "Event city"});
    const previous = within(screen.getByRole("region", {name: publicFormsCopy.reuseTitle}));
    expect(previous.getByText("Pune")).toBeTruthy();
    expect(previous.getByText("Relaxed")).toBeTruthy();
    expect(previous.getByText("Walks, Quiz nights")).toBeTruthy();
    expect(screen.queryByRole("checkbox", {name: "Your note"})).toBeNull();
    expect((previewCity as HTMLInputElement).checked).toBe(false);
    expect((screen.getByRole("button", {name: "Use selected answers"}) as HTMLButtonElement)
      .disabled).toBe(true);
    for (const name of ["Event city", "Running pace", "Activities"]) {
      fireEvent.click(screen.getByRole("checkbox", {name}));
    }
    fireEvent.click(screen.getByRole("button", {name: "Use selected answers"}));
    expect(screen.getByRole("radio", {name: "Pune"}).getAttribute("aria-checked"))
      .toBe("true");
    expect(screen.getByRole("radio", {name: "Relaxed"}).getAttribute("aria-checked"))
      .toBe("true");
    await review();
    expect(reviewAnswer("Event city")).toBe("Pune");
    expect(reviewAnswer("Home city")).toBe("Mumbai, Maharashtra");
    expect(reviewAnswer("Your note")).toBe("Keep my manual answer");
    expectUncheckedMessaging();
    expect((screen.getByRole("checkbox", {name: "Share my answers"}) as HTMLInputElement)
      .checked).toBe(false);
    expect(formApi.saveOrganizerFormResponseDraft).toHaveBeenLastCalledWith(
      expect.objectContaining({answers: {home: "in-mh-mumbai", destination: "destination_pune",
        pace: "pace_easy", interests: ["walk_id", "quiz_id"], note: "Keep my manual answer"},
      consentAccepted: false, messagingChoices: {termsVersion: "form-whatsapp-v1",
        organizerWhatsapp: false, catchWhatsapp: false}}));
  });
});

it("renders honest review fallbacks for missing/deprecated metadata and scalar/empty answers", () => {
  const questions = [canonicalCity, pace, interests, note,
    {...pace, questionId: "count", label: "Count", kind: "number"},
    {...pace, questionId: "flag", label: "Flag", kind: "boolean"},
    {...pace, questionId: "empty", label: "Empty"},
  ];
  const section = {...displaySection, questions};
  usePublicFormController.mockReturnValue({stage: "review",
    form: {...displayForm, cityOptions: undefined,
      definition: {...displayForm.definition, sections: [section]}},
    visibleSections: [section], answers: {home: "in-mh-mumbai", pace: "retired_pace",
      interests: ["walk_id", "deleted_id"], note: "pace_easy", count: 0, flag: false},
    consentAccepted: false, messagingChoices: {organizerWhatsapp: false, catchWhatsapp: false},
    status: {message: "", tone: ""}, pending: false,
  });
  const view = render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
  expect(reviewAnswer("Home city")).toBe("in-mh-mumbai");
  expect(reviewAnswer("Running pace")).toBe("retired_pace");
  expect(reviewAnswer("Activities")).toBe("Walks, deleted_id");
  expect(reviewAnswer("Your note")).toBe("pace_easy");
  expect(reviewAnswer("Count")).toBe("0");
  expect(reviewAnswer("Flag")).toBe("No");
  expect(reviewAnswer("Empty")).toBe("Not answered");
  expect(within(view.container).queryByText("Relaxed", {selector: "dd"})).toBeNull();
});

describe("public form code and link recovery", () => {
  function renderIdentity(patch: Record<string, unknown>, identityPolicy = "emailOrPhoneVerified") {
    const controls = {resendCode: vi.fn(), changePhoneNumber: vi.fn(), resendEmailLink: vi.fn(), changeEmail: vi.fn()};
    usePublicFormController.mockReturnValue({
      form: {organizer: {name: "Neemwood Run Club"}, definition: {sections: [], identityPolicy,
        appearance: {preset: "minimal"}}},
      status: {message: "", tone: ""}, pending: false, phoneNumber: "+919999999999", email: "maya@example.test",
      code: "", setCode: vi.fn(), handleCodeSubmit: vi.fn(), recaptchaContainerId: "test-recaptcha",
      resendIn: 0, ...controls, ...patch,
    });
    render(<MemoryRouter><PublicFormPage /></MemoryRouter>);
    return controls;
  }

  it("offers resend and change number on the code step", () => {
    const controls = renderIdentity({stage: "phoneCode"});
    expect(screen.getByText("We sent a code to +91 99999 99999.")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: phoneCodeCopy.resend}));
    expect(controls.resendCode).toHaveBeenCalledOnce();
    fireEvent.click(screen.getByRole("button", {name: publicFormsCopy.changePhone}));
    expect(controls.changePhoneNumber).toHaveBeenCalledOnce();
  });

  it("counts down instead of offering resend while the code is fresh", () => {
    renderIdentity({stage: "phoneCode", resendIn: 42});
    expect(screen.getByText("Didn’t get it? Resend in 0:42")).toBeTruthy();
    expect(screen.queryByRole("button", {name: phoneCodeCopy.resend})).toBeNull();
    expect(screen.getByRole("button", {name: publicFormsCopy.changePhone})).toBeTruthy();
  });

  it("offers resend, change address and back once an email link is sent", () => {
    const controls = renderIdentity({stage: "emailSent"});
    expect(screen.getByRole("heading", {name: publicFormsCopy.emailSentTitle})).toBeTruthy();
    expect(screen.getByText("We sent a link to maya@example.test.")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: publicFormsCopy.resendEmailLink}));
    expect(controls.resendEmailLink).toHaveBeenCalledOnce();
    fireEvent.click(screen.getByRole("button", {name: publicFormsCopy.changeEmail}));
    fireEvent.click(screen.getByRole("button", {name: publicFormsCopy.identityBack}));
    expect(controls.changeEmail).toHaveBeenCalledTimes(2);
  });

  it("counts down the email resend and drops a Back that would repeat Change email address", () => {
    renderIdentity({stage: "emailSent", resendIn: 75}, "emailVerified");
    expect(screen.getByText("Didn’t get it? Resend in 1:15")).toBeTruthy();
    expect(screen.queryByRole("button", {name: publicFormsCopy.resendEmailLink})).toBeNull();
    expect(screen.getByRole("button", {name: publicFormsCopy.changeEmail})).toBeTruthy();
    expect(screen.queryByRole("button", {name: publicFormsCopy.identityBack})).toBeNull();
  });

  it("holds the recovery controls while a request is in flight", () => {
    const controls = renderIdentity({stage: "emailSent", pending: true});
    fireEvent.click(screen.getByRole("button", {name: publicFormsCopy.resendEmailLink}));
    fireEvent.click(screen.getByRole("button", {name: publicFormsCopy.changeEmail}));
    expect(controls.resendEmailLink).not.toHaveBeenCalled();
    expect(controls.changeEmail).not.toHaveBeenCalled();
  });
});
