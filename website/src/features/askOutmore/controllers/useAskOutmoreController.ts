import {useMutation} from "@tanstack/react-query";
import {createContext, createElement, useContext, useState, type FormEvent, type ReactNode} from "react";
import {askOutmorePanelCopy as copy, askOutmoreFormats, askOutmoreMaxQuestion} from "@content/askOutmorePanel";
import {websiteCities} from "@content/markets";
import type {AskOutmoreAnswer, AskOutmoreQuestion} from "../../../shared/firebase/firebase";
import {randomHex} from "../../../shared/api/tryItCommands";
import {readCityChoice} from "../../marketing/model/cityChoice";
import {askOutmoreFormatFor, askOutmoreTurnState, askOutmoreWhatsappHref, type AskOutmoreTurn} from "../model/askOutmoreModel";

/** Answers one question: the site's Function unless a story or test provides another. */
export type AskOutmoreClient = (payload: AskOutmoreQuestion) => Promise<AskOutmoreAnswer>;
const siteClient: AskOutmoreClient = async (payload) => (await import("../../../shared/firebase/firebase")).askOutmoreQuestion(payload);
const clientContext = createContext<AskOutmoreClient>(siteClient);

/**
 * Gives askOutmore inside `children` this client.
 *
 * @internal stories and tests answer the questions themselves
 */
export function provideAskOutmoreClient(client: AskOutmoreClient, children: ReactNode): ReactNode {
  return createElement(clientContext.Provider, {value: client}, children);
}

const cities = websiteCities.filter((city) => city.status !== "paused");

/**
 * One conversation with askOutmore, for as long as the page is open: its
 * questions and answers, and the city and format that go with them to a
 * person on WhatsApp. Nothing is kept in the browser.
 */
export function useAskOutmoreController(path: string) {
  const client = useContext(clientContext);
  const [conversationId] = useState(randomHex);
  const [turns, setTurns] = useState<readonly AskOutmoreTurn[]>([]);
  const [question, setQuestion] = useState("");
  const [missing, setMissing] = useState(false);
  const [city, setCity] = useState<string | null>(() => readCityChoice()?.slug ?? null);
  const [format, setFormat] = useState<string | null>(() => askOutmoreFormatFor(path));
  const settle = (id: string, state: AskOutmoreTurn["state"]) =>
    setTurns((all) => all.map((turn) => turn.id === id ? {...turn, state} : turn));
  const asking = useMutation({
    mutationFn: ({turn, earlier}: {turn: AskOutmoreTurn; earlier: readonly string[]}) => client({
      conversationId, requestId: turn.id, question: turn.question, path,
      ...(earlier.length ? {earlierQuestions: [...earlier]} : {}),
      ...(city ? {city} : {}), ...(format ? {format} : {}),
    } as AskOutmoreQuestion),
    onSuccess: (response, {turn}) => settle(turn.id, askOutmoreTurnState(response)),
    onError: (_error, {turn}) => settle(turn.id, {name: "failed"}),
  });
  const send = (turn: AskOutmoreTurn) => {
    const before = turns.filter(({id}) => id !== turn.id);
    asking.mutate({turn, earlier: before.slice(-3).map((item) => item.question)});
  };
  const ask = (typed: string) => {
    const text = typed.trim().slice(0, askOutmoreMaxQuestion);
    setMissing(text.length < 2);
    if (text.length < 2 || asking.isPending) return;
    const turn: AskOutmoreTurn = {id: randomHex(), question: text, state: {name: "asking"}};
    setTurns([...turns, turn]);
    setQuestion("");
    send(turn);
  };
  const cityLabel = cities.find(({slug}) => slug === city)?.label ?? null;
  const formatLabel = askOutmoreFormats.find(({id}) => id === format)?.label ?? null;
  return {
    turns, question, city, format, cities,
    busy: asking.isPending,
    problem: missing ? copy.panel.required : null,
    whatsappHref: askOutmoreWhatsappHref(turns, {city: cityLabel, format: formatLabel}),
    setCity, setFormat, ask,
    setQuestion(value: string) {
      setMissing(false);
      setQuestion(value);
    },
    submit(event: FormEvent) {
      event.preventDefault();
      ask(question);
    },
    retry(turn: AskOutmoreTurn) {
      if (asking.isPending) return;
      settle(turn.id, {name: "asking"});
      send(turn);
    },
  };
}
export type AskOutmoreController = ReturnType<typeof useAskOutmoreController>;
