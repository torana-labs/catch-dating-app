import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {createContext, createElement, useContext, useEffect, useState, useSyncExternalStore, type FormEvent, type ReactNode} from "react";
import type {DemoNight} from "@content/demoNight";
import type {DemoNightControl, DemoNightSession, TryItRehearsalPayload} from "../../../shared/firebase/firebase";
import {createTryItCommandClient, randomHex, tryItProblemFor, type TryItCommandClient} from "../../../shared/api/tryItCommands";
import {createNightPlanFlow} from "../../tryIt/model/nightPlanFlow";
import {nightRehearsalGuestUrl} from "../../tryIt/model/nightPlanModel";
import {demoNightView, type DemoNightStarted} from "../model/demoNightModel";

/** What a demo night runs against: the site's Firebase unless a story or test provides others. */
export interface DemoNightDeps {
  readonly client?: TryItCommandClient;
  readonly start?: (payload: TryItRehearsalPayload) => Promise<{sessionId: string; guestUrl: string}>;
  readonly read?: (sessionId: string) => Promise<DemoNightSession>;
  readonly control?: (payload: DemoNightControl) => Promise<DemoNightSession>;
}
const demoNightDepsContext = createContext<DemoNightDeps>({});

/**
 * Gives the demo nights inside `children` these dependencies.
 *
 * @internal stories and tests answer the calls themselves
 */
export function provideDemoNightDeps(deps: DemoNightDeps, children: ReactNode): ReactNode {
  return createElement(demoNightDepsContext.Provider, {value: deps}, children);
}

const site = () => import("../../../shared/firebase/firebase");
/** How often the desk reads the room while it is on screen: well under the callable's 90 a minute. */
const pollMs = 5_000;

/**
 * The plan-a-night tool's flow (features/tryIt) for a night picked here: its
 * phone and profile steps, then night.plan. Once it has a plan, the practice
 * session starts by itself, so a visitor with a confirmed phone taps once.
 */
export function useDemoNightController() {
  const deps = useContext(demoNightDepsContext);
  const [night, setNight] = useState<DemoNight | null>(null);
  const [started, setStarted] = useState<DemoNightStarted | null>(null);
  const [flow] = useState(() => createNightPlanFlow({
    client: deps.client ?? createTryItCommandClient(),
    rehearse: async (payload) => {
      try {
        const answer = await (deps.start ?? (await site()).createTryItRehearsal)(payload);
        const guestUrl = nightRehearsalGuestUrl(answer.guestUrl);
        if (!guestUrl) return {ok: false, problem: "failed"};
        setStarted({sessionId: answer.sessionId, guestUrl});
        return {ok: true, guestUrl};
      } catch (error) {
        return {ok: false, problem: tryItProblemFor(error).problem};
      }
    },
  }));
  useEffect(() => {
    flow.resume();
    return () => flow.dispose();
  }, [flow]);
  const state = useSyncExternalStore(flow.subscribe, flow.getState, flow.getState);
  const planned = state.stage.name === "plan" && state.busy === null && state.rehearsal.name === "idle";
  useEffect(() => {
    if (planned) void flow.tryWithFriend();
  }, [flow, planned]);

  return {
    night, started, state, flow,
    pick(next: DemoNight) {
      setStarted(null);
      setNight(next);
      flow.startOver();
      flow.setFormat(next.format);
      flow.setGuests(String(next.guests));
      void flow.submit();
    },
    leave() {
      flow.startOver();
      setStarted(null);
      setNight(null);
    },
    retryStart: () => void flow.tryWithFriend(),
    continueAccount(event?: FormEvent) {
      event?.preventDefault();
      void flow.continueAccount();
    },
  };
}
export type DemoNightController = ReturnType<typeof useDemoNightController>;

/** The host's desk for one running demo night: the room as the server sees it, and moving it along. */
export function useDemoNightDeskController({sessionId}: DemoNightStarted) {
  const deps = useContext(demoNightDepsContext);
  const client = useQueryClient();
  const queryKey = ["demoNight", sessionId];
  const query = useQuery({
    queryKey,
    queryFn: async () => (deps.read ?? (await site()).readDemoNight)(sessionId),
    refetchInterval: ({state}) => state.data && demoNightView(state.data).ended ? false : pollMs,
  });
  const move = useMutation({
    mutationFn: async (action: "advance" | "complete") => {
      // A guest's tap moves the revision on, so the desk reads it just before each move.
      const {session} = await (deps.read ?? (await site()).readDemoNight)(sessionId);
      return (deps.control ?? (await site()).controlDemoNight)({
        sessionId, action, expectedRevision: session.runtimeRevision, clientActionId: `demo_${randomHex()}`});
    },
    onSuccess: async (answer) => {
      // A read already on its way would put the earlier moment back.
      await client.cancelQueries({queryKey});
      client.setQueryData(queryKey, answer);
    },
  });
  const view = query.data ? demoNightView(query.data) : null;
  return {
    view,
    stale: query.isError,
    moving: move.isPending,
    moveFailed: move.isError,
    moveOn: () => { if (view && !move.isPending) move.mutate(view.next); },
  };
}
