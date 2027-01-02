import {demoNightCopy as copy} from "@content/demoNight";
import {interpolateContent as fill} from "@content/interpolate";
import type {DemoNightSession} from "../../../shared/firebase/firebase";

/** The practice session a visitor started: the host's id for it and the guests' link. */
export interface DemoNightStarted {
  readonly sessionId: string;
  readonly guestUrl: string;
}

export interface DemoNightView {
  readonly moment: {readonly title: string; readonly body: string};
  readonly arrived: string;
  readonly help: string | null;
  readonly ended: boolean;
  /** What the desk's button does next: the last moment ends the night. */
  readonly next: "advance" | "complete";
}

const inTheRoom: ReadonlySet<string> = new Set(["present", "late", "returned", "walkIn"]);

/** What the host's desk shows for a practice session as the server answered it. */
export function demoNightView({session, actors}: DemoNightSession): DemoNightView {
  const last = copy.desk.moments.length - 1;
  const step = Math.min(last, Math.max(0, session.activeStepIndex));
  const help = actors.filter((actor) => actor.helpRequested).length;
  return {
    moment: copy.desk.moments[step],
    arrived: fill(copy.desk.arrived, {arrived: String(actors.filter((actor) => inTheRoom.has(actor.status)).length), total: String(actors.length)}),
    help: help === 0 ? null : help === 1 ? copy.desk.help.one : fill(copy.desk.help.other, {count: String(help)}),
    ended: session.status === "complete" || session.status === "expired",
    next: step >= last - 1 ? "complete" : "advance",
  };
}
