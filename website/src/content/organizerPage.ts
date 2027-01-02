import {brand} from "./brand.ts";

/**
 * The words every unclaimed listing carries, wherever it shows: the
 * organizer page's hero tag and the two actions beside it, the short label
 * and report link on organizer cards, and the claim block. Counsel reviews
 * this wording (owner decision 3, 19 Nov 2026), so it lives only here: a
 * change is a one-line edit. An organizer who has claimed their page shows
 * none of it. No dating wording, and no claim about the organizer beyond
 * where the page came from.
 */
export const unclaimedListingCopy = {
  /** The organizer page's hero tag. */
  tag: `Unclaimed · Not affiliated with ${brand.name}. Built from public pages.`,
  /** The same label, short enough for an organizer card. */
  cardLabel: "Unclaimed · Not affiliated",
  claimAction: "Claim this page",
  /** The page's own report link, in the same words on every page. */
  reportActionLabel: "Report or remove this listing",
  /** A card's report link, and its accessible name, which says whose listing. */
  cardReport: "Report",
  cardReportLabel: (name: string) => `Report or remove the listing for ${name}`,
  /** The claim block at the foot; the page offers removal once, beside its tag. */
  claim: {
    body: "Claim this page to edit it, add events and take bookings.",
    pending: "A claim for this page is being reviewed.",
  },
} as const;

/**
 * Copy for the organizer page (/organizers/<slug>/), a link-in-bio page. The
 * section headings are the ones the app shares
 * (contracts/catalogs/public_page_layout.json).
 */
export const organizerPageCopy = {
  verifiedLabel: "Verified organizer",
  /** What follows each number under the name. */
  stats: {
    followers: (count: number) => (count === 1 ? "follower" : "followers"),
    waiting: "waiting for the next event",
    /** The average counts reviews from people who booked here. */
    reviews: (count: number) => `from ${count} ${count === 1 ? "review" : "reviews"}`,
    hosted: (count: number) => (count === 1 ? "event hosted" : "events hosted"),
  },
  /** Owner-set labels under the name. */
  labels: {womenLed: "Women-led"},
  follow: "Follow",
  following: "Following",
  share: "Share",
  followNote: "Follow with just your phone number. New dates can come on WhatsApp.",
  coverAlt: (name: string) => `An event with ${name}`,
  shareCaption: "Print it on a poster or show it at the start line.",
  copyLink: "Copy link",
  copied: "Copied",
  copyFailed: "Copy the address from the browser bar.",
  qrLabel: (url: string) => `QR code for ${url}`,
  followSheet: {
    phoneTitle: "Hear about the next event first",
    phoneBody: (name: string) => `A WhatsApp message when ${name} opens a new plan. No app or account needed.`,
    phoneLabel: "Mobile number",
    phonePlaceholder: "98765 43210",
    sendCode: "Send code",
    codeTitle: "Enter the 6-digit code",
    codeLabel: "6-digit code",
    codeBody: (phone: string) => `Sent to ${phone}.`,
    confirm: "Follow",
    doneTitle: (name: string) => `You’re following ${name}.`,
    doneBody: (whatsapp: boolean) => (whatsapp ?
      "We’ll message you on WhatsApp when this organizer posts an update, at most 4 times a month." :
      `Their new plans will show in ${brand.name} when you sign in with this number.`),
    /** Must match the reviewed consent copy follower-whatsapp-v1 on the server. */
    whatsappTick: "Send me this organizer’s updates on WhatsApp. Reply STOP to stop.",
    invalidPhone: "Enter a 10-digit mobile number",
    invalidCode: "Enter the 6-digit code",
    failed: "That didn’t work. Try again in a moment.",
  },
  countdown: (days: number) =>
    days <= 0 ? "today" : days === 1 ? "tomorrow" : days < 14 ? `in ${days} days` : `in ${Math.round(days / 7)} weeks`,
  linksLabel: "Links",
  instagram: "Instagram",
  /** Ends a row's line when another site sells the event. */
  soldOn: (source: string) => `on ${source}`,
  book: "Book",
  details: "Details",
  getTickets: "Get tickets",
  spotsLeft: (count: number) => `${count} ${count === 1 ? "place" : "places"} left`,
  full: "Full",
  waitlist: "Waitlist open",
  registerOn: (source: string) => `Register on ${source}`,
  ticketsOn: (source: string) => `Tickets on ${source}`,
  photos: {
    alt: (name: string, index: number) => `Photo ${index} from ${name}`,
    title: (title: string, month: string) => `${title}, ${month}`,
    went: (count: number) => `${count.toLocaleString("en-IN")} went`,
  },
  writeReview: "Write a review",
  ratingLabel: (stars: number) => `${stars} out of 5`,
  /** The stars of every published review, over the latest ones. */
  starCounts: {
    label: "Reviews by stars",
    row: (stars: number) => (stars === 1 ? "1 star" : `${stars} stars`),
    /** The score under the name counts fewer reviews than the bars do. */
    note: (count: number, scoreCountsFewer: boolean) => `All ${count.toLocaleString("en-IN")} published reviews.${scoreCountsFewer ?
      ` The score above counts only people who booked on ${brand.name}.` : ""}`,
  },
  reviewForm: {
    starsLabel: "How was it?",
    textLabel: "What should people know?",
    textPlaceholder: "What it was like, who it suits, anything to know before going",
    nameLabel: "Your first name",
    submit: "Post review",
    noStars: "Choose a star rating",
    tooShort: "Write at least 20 characters",
    tooLong: "Keep it under 1,000 characters",
    noName: "Add your first name",
    failed: "Your review didn’t post. Try again in a moment.",
    done: (name: string) => `Thanks, ${name}. Your review is up, marked unverified because you didn’t book this event on ${brand.name}.`,
    pending: (name: string) => `Thanks, ${name}. Your review will show here, marked unverified, once it passes a quick check.`,
  },
  /** The rows of About. */
  facts: {
    formats: "What they do",
    when: "When",
    mostly: (day: string, time: string) => `Mostly ${day}s, ${time}`,
    turnout: "How many come",
    about: (count: number) => `About ${count}`,
    price: "Usual price",
    /** In rupees: "₹499", or "Free to ₹799, most are free". */
    priceRange: (low: number, high: number, mostlyFree: boolean) => {
      const label = (amount: number) => (amount === 0 ? "Free" : `₹${amount.toLocaleString("en-IN")}`);
      if (low === high) return label(low);
      return `${label(low)} to ${label(high)}${mostlyFree ? ", most are free" : ""}`;
    },
  },
  /** Who made the page. */
  credits: {
    claimed: `Made with ${brand.name}`,
    makeOne: "Make a page like this",
    generated: (names: readonly string[]) => `Built by ${brand.name} from public ${names.length ? `${names.join(" and ")} pages` : "pages"}.`,
  },
} as const;
