import {brand} from "./brand.ts";

export const eventDetailCopy = {
  hero: {
    guestAction: "Check event access",
    webRegistration: {
      nameLabel: "Your name",
      namePlaceholder: "Name for the event roster",
      phoneLabel: "Mobile number",
      phonePlaceholder: "98765 43210",
      codeLabel: "6-digit OTP",
      sendCodeAction: "Send OTP",
      registerAction: "Register",
      confirmAction: "Verify and register",
      codeSent: "OTP sent. Enter the code from your phone.",
      success: "You are registered. The organizer now has you on the event roster.",
      alreadyRegistered: "You were already registered. Your roster place is confirmed.",
      waitlisted: "The event is full, so you are now on the organizer's waitlist.",
      whatsappConsent:
        "Send me future event announcements from this organizer on WhatsApp",
      smsConsent:
        "Send me future event announcements from this organizer by text message",
      consentDetail:
        "Optional and separate from registration. Only selected channels are added; imported guest lists never count as consent. You can unsubscribe from any message.",
      missingName: "Enter the name the organizer should use.",
      invalidPhone: "Use a mobile number with country code, such as +91.",
      invalidCode: "Enter the 6-digit OTP.",
      verificationExpired: "That verification expired. Send a new OTP to continue.",
      tooManyRequests: "Too many attempts were made. Wait a little, then request a new OTP.",
      eventUnavailable: "Registration changed while you were signing up. Refresh the event page for the latest availability.",
      genericError: "Something went wrong. Please try again.",
    },
  },
} as const;

export const publicCheckoutCopy = {
  eventAccess: "Prepare for your event",
  previousBookingLink: "Check the previous payment",
  bookingLink: "Open your booking page",
  bookingTitle: "Your event booking",
  bookingBody: "Check your place, payment or refund using your verified phone number.",
  closedRecovery: "New registration is closed. Verify your phone to manage an existing paid booking.",
  noBookingTitle: "No paid booking found",
  startAgain: "Review a new booking",
  previousCheckout: (amount: string) => `You’re starting a new booking. The previous ${amount} checkout remains in your payment history; any refund is handled separately.`,
  noBooking: "No paid booking was found for this phone number. Contact the organizer if you need help.",
  loading: "Checking registration",
  reviewTitle: "Review your booking",
  reviewBody: `Check the price and cancellation policy before reserving your seat. Your place is confirmed after ${brand.name} verifies payment.`,
  unavailable: "Registration is unavailable right now. Try again or contact the organizer.",
  organizerPaymentsNotReady:
    "Paid booking is unavailable until the organizer connects their payment account. You have not been charged.",
  nameError: "Enter the name you want on the guest list.",
  alreadyRegistered: "You’re already on the guest list. No new payment is needed.",
  admissionUnavailable: "Your payment was recorded, but we couldn’t confirm your current place. Contact your host before paying again.",
  reviewCurrentTerms: "Review current registration",
  quoteChanged: "Registration details may have changed. Refresh and review them before trying again.",
  /** The price moved between showing it and paying, such as an early-bird price that rose; the new one is already shown. */
  priceChanged: (amount: string) => `The price is now ${amount}. Check it and book again. You haven’t been charged.`,
  eventChanged: "This event has changed. Check it and book again. You haven’t been charged.",
  signedIn: (phone: string) => `Phone verified: ${phone}`,
  pay: (amount: string) => `Reserve a seat and pay ${amount}`,
} as const;

/** The calendar file a booked guest can save. */
export const eventCalendarCopy = {
  add: "Add to calendar",
} as const;

export const guestEventCopy = {
  close: "Close", details: "View your status",
  register: "Reserve a place", book: "Book now",
  ready: "Continue to see your next step. No app download needed.",
  registrationReady: "Review your details to reserve a place.",
  bookingReady: "Review the current price and terms before paying.",
  changeAccount: "Use another account",
  loading: "Checking your event status…", phone: "Mobile number", code: "6-digit OTP",
  continue: "Continue with phone", verify: "Verify phone", refresh: "Refresh status",
  invalidPhone: "Enter your phone with its country code.",
  invalidCode: "Check your verification code and try again.",
  verificationExpired: "That code expired. Request a new one.",
  tooManyRequests: "Too many attempts. Wait a few minutes, then try again.",
  verificationFailed: "Phone verification could not start. Check your number and current account, then try again.",
  unavailable: "Your event status is unavailable. Refresh before continuing.",
  apply: "Apply to attend", offer: "Review your offer", payment: "Manage booking and payment",
  runtime: "Prepare for your event", help: "Get help",
  status: {
    apply: "This event requires an application before booking.",
    applicationPending: "Your application is awaiting review. No seat has been reserved.",
    applicationWaitlisted: "Your application is on the review waitlist. This is not a confirmed place or an event seat waitlist.",
    declined: "Your application has not been approved for this event.",
    awaitingOffer: "Your application is approved. The host must confirm your event offer or admission before you can continue. Approval does not reserve a seat.",
    offer: "Your event offer is ready to review. Current eligibility and capacity are checked when you continue.",
    registered: "Your place is confirmed. Venue check-in is a separate step when you arrive.",
    seatWaitlisted: "You are on the event seat waitlist. Your place is not yet confirmed.",
    recoverPayment: "A booking payment needs your attention. Continue the existing payment before starting another.",
    closed: "New registration is closed. Existing payment receipts remain available below.",
    unsupported: "This event requires a host-managed admission path that is not available for self-service booking here. Membership or application approval does not bypass its restrictions.",
    unavailable: "The next step could not be verified. Contact the host or try again.",
  },
};

/** Pairs and teams a booked guest can start, join from a link, or leave. */
export const eventEntryCopy = {
  title: {pair: "Your partner", team: "Your team"},
  invitedFirst: "You've been invited to join someone. Book your place first, then join them here.",
  loading: "Opening your invitation…",
  unavailable: "Your invitation couldn't be opened. Your booking isn't affected.",
  retry: "Try again",
  alone: {
    pair: "Coming alone? There's nothing to do. You'll get a partner when pairs are made.",
    team: "Coming alone? There's nothing to do. You'll get a team when teams are made.",
  },
  name: {pair: "Pair name (optional)", team: "Team name (optional)"},
  nameHint: "The organizer and anyone you invite can see it.",
  start: {pair: "Start a pair", team: "Start a team"},
  join: (name: string) => `Join ${name}`,
  invitedTo: (name: string, places: number) =>
    `You're invited to join ${name}. There's room for ${places} more.`,
  full: (name: string) => `${name} is full.`,
  gone: {
    pair: "The pair you were invited to isn't taking new people.",
    team: "The team you were invited to isn't taking new people.",
  },
  placesLeft: (places: number) =>
    `Room for ${places} more. Anyone you invite books their own place.`,
  invite: "Share invite link",
  shareTitle: (name: string) => `Join ${name}`,
  copied: "Invite link copied.",
  copyFailed: (url: string) => `Copy this link to invite people: ${url}`,
  leave: (name: string) => `Leave ${name}`,
  closed: {
    pair: "Pairs can't change anymore. The organizer will tell you who you're with.",
    team: "Teams can't change anymore. The organizer will tell you which one you're in.",
  },
  failed: "That didn't work. Check your connection and try again.",
};

export const approvalNotificationCopy = {
  title: "Application updates (optional)",
  explanation: "Choose how to hear when your application is approved. These choices do not affect admission or reserve a seat. You can return here to turn them off.",
  unavailable: "Automatic updates are not available yet. Check your application status here.",
  loading: "Loading notification choices…",
  error: "Could not update your choices. Refresh and try again.",
  saved: "Notification choices saved.",
  save: "Save notification choices",
  email: "Email address (optional)",
  verify: "Verify email",
  refresh: "Refresh verification and choices",
  verificationSent: "Check your email for the verification link, then return here and refresh. Email updates remain off until you select and save them.",
  verifyFirst: "Verify an email on this account to enable email updates.",
} as const;

/**
 * The event page (CAT-252). Imported events carry only title, time, place,
 * price and description, so every other section has a quiet absence.
 * Refund windows match functions/src/domain/events/eventPolicy.ts.
 */
export const eventPageCopy = {
  share: "Share",
  shareCopied: "Link copied",
  shareFailed: "Couldn’t copy the link. Copy it from the address bar.",
  verified: "Verified",
  rating: (rating: string, count: number) => `${rating} from ${count} ${count === 1 ? "review" : "reviews"}`,
  photoAlt: (title: string) => `Photo for ${title}`,
  timeRange: (start: string, end: string) => `${start} to ${end}`,
  status: {
    cancelled: {title: "This event is cancelled", body: "The organizer called it off."},
    ended: "This event has ended",
  },
  perPlace: "a place",
  placesLeft: (count: number) => `${count} ${count === 1 ? "place" : "places"} left`,
  full: "Full",
  ticketsOn: (source: string) => `Tickets on ${source}`,
  /** The price while the host hides it until booking opens. */
  priceHidden: "Price when booking opens",
  /** Under an early-bird price that can still go up. */
  priceRises: "The price goes up as places fill.",
  /** Where the host of an event listed from elsewhere sells its tickets instead. */
  ticketPlatforms: {
    generic: "the organizer’s site", luma: "Luma", eventbrite: "Eventbrite", partiful: "Partiful",
    posh: "Posh", bookmyshow: "BookMyShow", district: "District", sortmyscene: "Sort My Scene", airbnb: "Airbnb",
  } as Record<string, string>,
  welcome: {
    introductions: {
      title: "A first hello",
      body: "Your host makes introductions at the start, so you have an easy reason to say hello.",
    },
    sharedActivities: {
      title: "Something to do together",
      body: "The activity gives every conversation a starting point, even if you arrive knowing nobody.",
    },
  },
  /** The plan's heading when the event has no usable time zone to name the part of the day. */
  planUndated: "The plan",
  offset: (minutes: number) => minutes === 0 ? "Start" : `+${minutes} min`,
  distance: (kilometres: string) => `${kilometres} km`,
  gettingThere: {
    openMaps: "Open in Google Maps",
    mapAlt: (place: string) => `Map of ${place}`,
    externalNote: (source: string) => `The exact meeting point is on the ${source} page.`,
  },
  /** Under the organizer's next events: following is how someone who can't make this one hears about the next. */
  follow: {
    title: "Hear about the next one first",
    body: "Follow with just your phone number. New dates can come on WhatsApp.",
    followers: (count: number) => `${count.toLocaleString("en-IN")} followers`,
    action: "Follow",
    actionLabel: (name: string) => `Follow ${name}`,
  },
  goodToKnow: {
    included: "What’s included",
    bring: "What to bring",
    accessibility: "Accessibility",
    cancellation: "Cancellation",
    joining: "How to join",
  },
  joining: {
    approval: "The organizer reviews requests before confirming places.",
    invitation: "You need an invitation or access code.",
    membership: "This event is for the organizer’s members.",
  },
  cancellation: {
    flexible: "Full refund if you cancel at least 6 hours before the start.",
    standard: "Full refund if you cancel at least 24 hours before the start.",
    strict: "Full refund if you cancel at least 72 hours before the start.",
  },
  goingNote: "After the event, stay in touch with anyone who went.",
  booking: {
    label: "Booking",
    close: "Close",
    book: "Book",
    getTickets: "Get tickets",
    /** The start button with the whole amount: "Book 2 · ₹598". */
    bookPlaces: "Book {count} · {amount}",
    externalNote: (source: string) => `Tickets for this event are sold on ${source}. You’ll finish booking there.`,
    externalAction: (source: string) => `Get tickets on ${source}`,
    phoneNote: "Your pass and updates come by text. No account needed.",
    securePayment: "Secure payment by Razorpay.",
  },
} as const;
