import {askOutmorePanelCopy as copy, askOutmoreFormats} from "@content/askOutmorePanel";
import {interpolateContent as fill} from "@content/interpolate";
import {whatsappChatHref} from "@content/site";
import type {AskOutmoreAnswer} from "../../../shared/firebase/firebase";

export type AskOutmoreReason = NonNullable<AskOutmoreAnswer["reason"]>;

/** One question in the conversation, and where it stands. */
export interface AskOutmoreTurn {
  /** The request's id: a retry sends the same one, so it is answered once. */
  readonly id: string;
  readonly question: string;
  readonly state:
    | {readonly name: "asking"}
    | {readonly name: "failed"}
    | {readonly name: "answered"; readonly answer: string; readonly sources: AskOutmoreAnswer["sources"]}
    | {readonly name: "handover"; readonly reason: AskOutmoreReason};
}

/** What the Function answered, as the conversation shows it. While it is off, a person answers. */
export function askOutmoreTurnState(response: AskOutmoreAnswer): AskOutmoreTurn["state"] {
  if (response.status === "answered" && response.answer) {
    return {name: "answered", answer: response.answer, sources: response.sources};
  }
  return {name: "handover", reason: response.reason ?? "unavailable"};
}

/** The kind of night a page is about: /host/quiz-nights/ is quiz nights. */
export function askOutmoreFormatFor(path: string): string | null {
  const type = path.split("/").filter(Boolean).at(-1);
  return askOutmoreFormats.some(({id}) => id === type) ? type ?? null : null;
}

export function askOutmoreSuggestions(path: string): readonly string[] {
  if (path.startsWith("/weddings/") || path.startsWith("/programmes/")) return copy.suggestions.weddings;
  return path.startsWith("/pricing/") ? copy.suggestions.pricing : copy.suggestions.hosts;
}

/** How much of the conversation the WhatsApp message carries: enough to go on with, short enough for a link. */
const MESSAGE_TURNS = 4;
const MESSAGE_LINE = 280;
const cut = (text: string) => text.length > MESSAGE_LINE ? `${text.slice(0, MESSAGE_LINE - 1).trimEnd()}…` : text;

/** The WhatsApp chat with the conversation, the city and what they host already typed. Nothing is sent until they send it. */
export function askOutmoreWhatsappHref(turns: readonly AskOutmoreTurn[], details: {city: string | null; format: string | null}): string {
  const lines = turns.slice(-MESSAGE_TURNS).flatMap(({question, state}) => [
    fill(copy.message.asked, {question: cut(question)}),
    ...(state.name === "answered" ? [fill(copy.message.answered, {answer: cut(state.answer)})] : []),
  ]);
  const about = [
    ...(details.city ? [fill(copy.message.city, {city: details.city})] : []),
    ...(details.format ? [fill(copy.message.format, {format: details.format})] : []),
  ];
  return whatsappChatHref([copy.message.opening, ...lines, ...about].join("\n"));
}
