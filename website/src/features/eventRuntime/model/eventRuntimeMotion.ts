import type {EventRuntimeLiveState} from "../../../shared/firebase/firebase";
import type {EventRuntimeCeremony} from "./eventRuntimeModel";

export const eventRuntimeCeremonyTickMs = 50;

export type EventRuntimeVisualAssetId = "pulse" | "sunrise";
export type EventRuntimeMarqueePhase =
  | "idle"
  | "anticipation"
  | "climax"
  | "settle";
type EventRuntimeRevealStatus = NonNullable<
  EventRuntimeLiveState["plan"]
>["revealStatus"];

export interface EventRuntimeMarqueeParticle {
  angleTurns: number;
  burstTurns: number;
  distance: number;
  driftTurns: number;
  sizeScale: number;
}

export interface EventRuntimeMarqueeFrame {
  phase: EventRuntimeMarqueePhase;
  phaseProgress: number;
  seedAngleTurns: number;
  tickProgress: number;
  particles: EventRuntimeMarqueeParticle[];
}

/** The checked-in art the apps play too; each loads only when it is shown. */
export const eventRuntimeVisualAssets: Record<
  EventRuntimeVisualAssetId,
  () => Promise<unknown>
> = {
  pulse: async () =>
    (await import("../../../../../assets/motion/event_success/pulse.json")).default,
  sunrise: async () =>
    (await import("../../../../../assets/motion/event_success/sunrise.json")).default,
};

const countdownPulses = 3;

/**
 * What the reveal plays at this frame, with the app's art for each phase: the
 * pulse through the countdown, then one sunrise across the climax and settle.
 */
export function eventRuntimeRevealAnimation(
  frame: Pick<EventRuntimeMarqueeFrame, "phase" | "phaseProgress">
): {assetId: EventRuntimeVisualAssetId; progress: number} | null {
  switch (frame.phase) {
    case "idle":
      return null;
    case "anticipation":
      return {assetId: "pulse", progress: (frame.phaseProgress * countdownPulses) % 1};
    case "climax":
      return {assetId: "sunrise", progress: frame.phaseProgress * 0.55};
    case "settle":
      return {assetId: "sunrise", progress: 0.55 + frame.phaseProgress * 0.45};
  }
}

export function resolveEventRuntimeMarqueeFrame(
  ceremony: EventRuntimeCeremony | null,
  revealStatus: EventRuntimeRevealStatus,
  atMillis: number
): EventRuntimeMarqueeFrame {
  if (!ceremony || revealStatus === "idle") return idleMarqueeFrame();
  const {presentation, seed, timeline} = ceremony;
  let phase: EventRuntimeMarqueePhase = "idle";
  let phaseProgress = 0;
  if (atMillis >= timeline.anticipationStartsAtMillis &&
      atMillis < timeline.climaxStartsAtMillis) {
    phase = "anticipation";
    phaseProgress = progressBetween(
      atMillis,
      timeline.anticipationStartsAtMillis,
      timeline.climaxStartsAtMillis
    );
  } else if (atMillis >= timeline.climaxStartsAtMillis &&
      atMillis < timeline.settleStartsAtMillis) {
    phase = "climax";
    phaseProgress = progressBetween(
      atMillis,
      timeline.climaxStartsAtMillis,
      timeline.settleStartsAtMillis
    );
  } else if (atMillis >= timeline.settleStartsAtMillis &&
      atMillis < timeline.completesAtMillis) {
    phase = "settle";
    phaseProgress = progressBetween(
      atMillis,
      timeline.settleStartsAtMillis,
      timeline.completesAtMillis
    );
  }
  const tempoMs = Math.round(60_000 / presentation.tempoBpm);
  const elapsed = Math.max(0, atMillis - timeline.anticipationStartsAtMillis);
  return {
    phase,
    phaseProgress,
    seedAngleTurns: seed / 0x1_0000_0000,
    tickProgress: tempoMs <= 0 ? 0 : (elapsed % tempoMs) / tempoMs,
    particles: deriveEventRuntimeMarqueeParticles(
      seed,
      presentation.particleDensity
    ),
  };
}

export function deriveEventRuntimeMarqueeParticles(
  seed: number,
  count: number
): EventRuntimeMarqueeParticle[] {
  return Array.from({length: count}, (_, index) => ({
    angleTurns: seededUnit(seed, index, 0),
    burstTurns: seededUnit(seed, index, 4),
    distance: 0.28 + seededUnit(seed, index, 1) * 0.68,
    driftTurns: seededUnit(seed, index, 3),
    sizeScale: 0.6 + seededUnit(seed, index, 2) * 0.9,
  }));
}

function idleMarqueeFrame(): EventRuntimeMarqueeFrame {
  return {
    phase: "idle",
    phaseProgress: 0,
    seedAngleTurns: 0,
    tickProgress: 0,
    particles: [],
  };
}

function progressBetween(value: number, start: number, end: number): number {
  if (end <= start) return 1;
  return Math.min(1, Math.max(0, (value - start) / (end - start)));
}

function seededUnit(seed: number, index: number, salt: number): number {
  let value = (
    seed ^
    Math.imul(index + 1, 0x9e3779b1) ^
    Math.imul(salt + 1, 0x85ebca6b)
  ) >>> 0;
  value = Math.imul(value ^ (value >>> 16), 0x7feb352d) >>> 0;
  value = Math.imul(value ^ (value >>> 15), 0x846ca68b) >>> 0;
  value = (value ^ (value >>> 16)) >>> 0;
  return value / 0xffff_ffff;
}
