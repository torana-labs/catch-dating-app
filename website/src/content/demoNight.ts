import {brand} from "./brand.ts";
import type {NightPlanFormat} from "./nightPlanTryIt.ts";

// /host/demo/'s ready-made nights (features/demoNight): three practice
// runs a visitor starts themselves. The band's heading stays in the
// page's JSON; the phone step's words are the try-it tools' (content/tryIt.ts).
// Every line describes the practice run as it goes. No dating wording.

const host = brand.stores.hostAppName;

export interface DemoNight {
  readonly id: string;
  /** What night.plan plans it as, and for how many. The practice run gets a sample guest for each. */
  readonly format: NightPlanFormat;
  readonly guests: number;
  readonly title: string;
  readonly body: string;
  readonly action: string;
}

export const demoNights: readonly DemoNight[] = [
  {id: "quiz", format: "quiz", guests: 40, title: "A quiz for 40", body: "Teams form as people arrive, then mix between rounds.", action: "Start the quiz"},
  {id: "run", format: "run", guests: 30, title: "A run for 30", body: "Pace groups before the start, and everyone together after it.", action: "Start the run"},
  {id: "supper", format: "dinner", guests: 24, title: "A supper for 24", body: "Tables of guests who haven’t met, and a reason to talk.", action: "Start the supper"},
];

export const demoNightCopy = {
  /** Under the three nights, before one is started. */
  first: "The first time, we ask for your phone number so the practice run is yours. Every guest is made up, and nothing is published, sent or charged.",
  starting: "Setting up your practice run…",
  back: "Choose another night",
  desk: {
    /** {night} is the night's own title: "A quiz for 40". */
    title: "{night} is running",
    lead: "You’re the host. Move the night along here and watch the phones change.",
    join: "Join as a guest",
    joinLead: "Scan the code with your phone, then ask someone next to you to scan it too. Each phone becomes a different sample guest.",
    qr: "QR code to join the practice run as a guest",
    open: "Open the guest’s view here",
    nowTitle: "Now",
    /** {arrived} of {total} sample guests. */
    arrived: "{arrived} of {total} guests checked in",
    help: {one: "1 guest asked for help", other: "{count} guests asked for help"},
    next: "Next part of the night",
    end: "End the night",
    stale: "We can’t reach your practice run right now. We’ll keep trying.",
    moveFailed: "That didn’t go through. Try again.",
    /** The practice run's moments, in the order it runs, with what the guests' phones show. */
    moments: [
      {title: "Before it starts", body: "Phones wait for you to open the night."},
      {title: "Guests arrive", body: "On your phone, tap Check in. You’ll see the count go up here."},
      {title: "First hello", body: "Each phone shows something to do or ask together."},
      {title: "Groups form", body: "Phones ask guests to find their group."},
      {title: "Everyone moves on", body: "Phones ask guests to move to the next round."},
      {title: "A short break", body: "Phones say the host has paused the room."},
      {title: "The reveal", body: "Phones show the reveal beginning."},
      {title: "Winding down", body: "Phones show how the night closes."},
      {title: "The end", body: "The night is over."},
    ],
    /** Practice runs expire (functions eventRehearsal: 24 hours). */
    kept: "Your practice run deletes itself after 24 hours.",
  },
  done: {
    title: "That’s a night, start to finish.",
    lead: `In ${host} you can practice your own event the same way, with your questions, your groups and your team.`,
    start: "Start free trial",
    again: "Try another night",
  },
  problems: {
    rate_limited: "You have several practice runs open. End one, or wait a while, then try again.",
    not_allowed: "We couldn’t start a practice run for this profile.",
    invalid: "We couldn’t set up this night. Try another one.",
  },
} as const;
