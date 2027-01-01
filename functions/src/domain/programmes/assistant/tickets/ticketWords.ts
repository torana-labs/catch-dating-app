// What the assistant says about a ticket, and which replies are a plain yes
// or no. English and Hindi are written out, like the holding replies; other
// languages get English.

import type {AssistantLanguage} from "../policy";
import type {TicketFlight} from "./ticketPlan";

const YES = new Set(["yes", "y", "yep", "yeah", "yes please", "ok", "okay",
  "correct", "right", "yes correct", "yes save", "save", "save it", "haan",
  "han", "haa", "ha", "ji", "haan ji", "ji haan", "sahi", "sahi hai",
  "हाँ", "हां", "जी", "जी हाँ", "जी हां", "हाँ जी", "हां जी", "सही", "सही है",
  "હા", "હા જી", "हो", "होय", "ஆம்", "ஆமா", "👍"]);
const NO = new Set(["no", "n", "nope", "no thanks", "wrong", "not right",
  "incorrect", "nahi", "nahin", "galat", "नहीं", "नही", "गलत", "ના", "नाही",
  "இல்லை", "👎"]);

/** Only a bare yes or no counts; anything longer is read as a message. */
export function ticketAnswer(text: string | null): "yes" | "no" | null {
  const plain = (text ?? "").normalize("NFC").toLowerCase()
    .replace(/[\u{1f3fb}-\u{1f3ff}]/gu, "").replace(/\ufe0f/gu, "")
    .replace(/[.,!।]+/gu, " ").replace(/\s+/gu, " ").trim();
  return YES.has(plain) ? "yes" : NO.has(plain) ? "no" : null;
}

const joinNames = (names: string[], and: string) => names.length < 2 ?
  names.join("") : `${names.slice(0, -1).join(", ")} ${and} ${
    names[names.length - 1]}`;

export function ticketQuestion(language: AssistantLanguage,
  flights: readonly TicketFlight[], names: ReadonlyMap<string, string>,
  timeZone: string, unmatched: number): string {
  const hindi = language === "hi";
  const when = (millis: number) => new Intl.DateTimeFormat(
    hindi ? "hi-IN-u-nu-latn" : "en-IN", {timeZone, weekday: "short",
      day: "numeric", month: "short", hour: "numeric", minute: "2-digit",
      hour12: true}).format(new Date(millis));
  const lines = (["inbound", "outbound"] as const).flatMap((kind) => {
    const same = flights.filter((flight) => flight.kind === kind);
    if (!same.length) return [];
    const [flight] = same;
    const route = `${flight.flightNumber}, ${flight.originIata} → ${
      flight.destinationIata}`;
    const people = joinNames(same.map((item) =>
      names.get(item.guestId) ?? ""), hindi ? "और" : "and");
    const at = when(flight.scheduledAtMillis);
    return [hindi ?
      `${kind === "inbound" ? "आना" : "वापसी"}: ${route}, ${at} ${
        kind === "inbound" ? "पर पहुँचेगी" : "पर उड़ेगी"}. ${people} के लिए।` :
      `${kind === "inbound" ? "Arriving" : "Leaving"}: ${route}, ${
        kind === "inbound" ? "lands" : "departs"} ${at}. For ${people}.`];
  });
  const left = !unmatched ? [] : [hindi ?
    `टिकट के ${unmatched} और नाम आपके परिवार की सूची में नहीं मिले, इसलिए उन्हें नहीं जोड़ा।` :
    `I couldn't match ${unmatched} other ${unmatched === 1 ? "name" : "names"} on the ticket to your invitation, so I've left ${unmatched === 1 ? "it" : "them"} out.`];
  return [
    hindi ? "आपके टिकट से मैंने यह पढ़ा:" : "Here's what I read from your ticket:",
    ...lines, ...left,
    hindi ? "क्या यह सही है? सहेजने के लिए YES लिखें, या NO अगर यह गलत है।" :
      "Is this right? Reply YES to save it, or NO if it's wrong.",
  ].join("\n");
}

export const ticketSaved = (language: AssistantLanguage): string =>
  language === "hi" ? "धन्यवाद, आपकी उड़ान सहेज ली गई है।" :
    "Thank you. Your flight is saved.";
