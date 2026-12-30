import {activeMarket} from "@content/markets";

const locale = activeMarket.locale;
const ordinal = (place: number) => {
  const tens = place % 100;
  const suffix = tens >= 11 && tens <= 13 ? "th" : ["th", "st", "nd", "rd"][place % 10] ?? "th";
  return `${place}${suffix}`;
};
// A time never breaks between its number and "am" or "pm".
const time = (millis: number) =>
  new Intl.DateTimeFormat(locale, {hour: "numeric", minute: "2-digit"}).format(millis).replace(/\s/gu, "\u00a0");

/** Words the guest page, the judge's page and the big screen share for one event's matches or stage turns. */
export const eventBoardCopy = {
  time,
  ordinal,
  versus: (left: string, right: string) => `${left} v ${right}`,
  undecided: "To be decided",
  winnerFrom: (place: string) => `Winner, ${place}`,
  loserFrom: (place: string) => `Loser, ${place}`,
  pool: (index: number) => `Pool ${String.fromCharCode(65 + index % 26)}${index >= 26 ? Math.floor(index / 26) + 1 : ""}`,
  advance: (count: number) => count === 1 ? "The top one goes through" : `Top ${count} go through`,
  round: (matchesInRound: number) => ({1: "Final", 2: "Semifinals", 4: "Quarterfinals"} as Record<number, string>)[matchesInRound] ??
    `Round of ${matchesInRound * 2}`,
  thirdPlace: "Third place",
  onNow: "On now",
  onStage: "On stage",
  upNext: "Up next",
  done: "Done",
  noShow: "Didn't play",
  stageOrder: "Stage order",
  finalPlaces: "Final places",
  minutesLeft: (minutes: number) => minutes > 0 ? `${minutes} min left` : minutes === 0 ? "Time's up" : `${-minutes} min over`,
  score: (scores: readonly number[]) => scores.join("–"),
  offlineSince: (millis: number) => `You're offline. This is what we had at ${time(millis)}.`,
};

export const guestMatchesCopy = {
  loading: "Loading your matches",
  failedTitle: "Your matches couldn't load",
  failedBody: "Check your connection and try again.",
  retry: "Try again",
  notYet: {
    match: {title: "No match yet", body: "Your court and time show up here once the organizer plans the matches."},
    turn: {title: "No stage time yet", body: "Your time on stage shows up here once the organizer sets the order."},
  },
  nothingNext: {title: "No match right now", body: "Your next court and time show up here once earlier matches finish."},
  notPlaying: "You aren't in the draw. You can still follow it here.",
  nextMatch: "Your next match",
  nextTurn: "Your turn on stage",
  onStageNow: "You're on stage now",
  courtAt: (court: string | null, at: string) => court ? `${court} at ${at}` : at,
  before: (count: number) => count === 0 ? "You're up next" : count === 1 ? "1 more before you" : `${count} more before you`,
  turnDone: "You've been on stage",
  turnDoneBody: "The results show up here once the organizer reveals them.",
  finalPlace: "Final place",
  placeOf: (place: number, count: number) => `${ordinal(place)} of ${count}`,
  withMark: (name: string, mark: number) => `${name}, with a mark of ${mark}`,
  confirmTitle: "Is this right?",
  confirmNote: (name: string) => `${name} sent this score.`,
  confirm: "Confirm",
  wrong: "It's wrong",
  enterTitle: "Enter the score",
  enterNote: (name: string) => `${name} will be asked to confirm it.`,
  send: "Send score",
  bothScores: "Enter both scores as whole numbers.",
  needsWinner: "One side needs a higher score to win.",
  waitingTitle: (name: string) => `Waiting for ${name} to confirm`,
  youSent: (score: string) => `You sent ${score}`,
  change: "Change the score",
  cancel: "Cancel",
  disputedTitle: "The two scores don't match",
  disputedBody: (own: string, theirs: string) => `You sent ${own} and they sent ${theirs}. The organizer will decide, or you can send it again.`,
  unsentTitle: "Not sent yet",
  unsentBody: (score: string) => `${score} is saved on this device. It sends by itself once you're online. Keep this page open.`,
  sendFailed: "That score wasn't sent. Try again.",
  yourMatches: "Your matches",
  notAgreed: "Not confirmed yet",
  points: (points: number) => points === 1 ? "1 point" : `${points} points`,
  record: (played: number, won: number) => `${played} played, ${won} won`,
  you: "You",
  showAll: (count: number) => `Show all ${count}`,
};

export const judgeCopy = {
  loading: "Loading the stage order",
  signInTitle: "Judge this event",
  signInBody: "Sign in with the phone number the organizer has for you.",
  signIn: "Sign in",
  notJudgeTitle: "You aren't a judge yet",
  notJudgeBody: (phone: string | null) => phone ?
    `Ask the organizer to add ${phone} as a judge, then check again.` :
    "Sign in with a phone number the organizer can add as a judge.",
  checkAgain: "Check again",
  changeAccount: "Use another number",
  noTurnsTitle: "The stage order isn't ready",
  noTurnsBody: "It shows up here once the organizer sets it.",
  notJudgedTitle: "There's nothing to judge here",
  notJudgedBody: "This event is decided by match scores.",
  emptyTitle: "Nobody is on stage yet",
  emptyBody: (name: string, at: string | null) => at ? `${name} goes first, at ${at}.` : `${name} goes first.`,
  betweenTitle: "Nobody is on stage right now",
  onStageNow: "On stage now",
  earlier: "Earlier on stage",
  yourMark: "Your mark",
  markRange: (minimum: number, maximum: number) => `${minimum} to ${maximum}`,
  markHint: (minimum: number, maximum: number) => `Give a whole number from ${minimum} to ${maximum}.`,
  note: "Note (optional)",
  privacy: "Only you and the organizer see your mark and note.",
  save: "Save mark",
  saved: (mark: number) => `Your mark is ${mark}`,
  unsent: (mark: number) => `Your mark is ${mark}. It's saved on this device and sends by itself once you're online. Keep this page open.`,
  change: "Change mark",
  back: "Back to the stage",
  alreadyOn: "Already on stage",
  addMark: "Add mark",
  saveFailed: "That mark wasn't saved. Try again.",
  revealedTitle: "The results are out",
  revealedBody: "Marks can't change anymore. Thank you for judging.",
  failedTitle: "This page couldn't load",
  failedBody: "Check your connection and try again.",
  retry: "Try again",
};

export const eventScreenCopy = {
  loading: "Loading the big screen",
  soon: {title: "Coming soon", body: "The schedule shows here once the organizer is ready."},
  betweenMatches: "Nobody is playing right now.",
  betweenTurns: "Nobody is on stage right now.",
  allDone: "That was the last one.",
  offline: (at: string) => `This screen is offline. It shows how things stood at ${at}.`,
  startedAt: (at: string) => `Started ${at}`,
  onNowAt: (court: string | null) => court ? `${court}, on now` : "On now",
  goneTitle: "This link doesn't work anymore",
  goneBody: "Ask the organizer for a new one.",
  failedTitle: "This screen couldn't load",
  failedBody: "Check the connection on this computer. It keeps trying by itself.",
};
