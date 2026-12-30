import type {AnimationItem} from "lottie-web/build/player/lottie_light";
import {
  type HTMLAttributes,
  useEffect,
  useRef,
} from "react";
import {useCatch} from "./components/catchRootContext";
import styles from "./motion.module.css";

export interface LottieAnimationControlProps
  extends Omit<HTMLAttributes<HTMLDivElement>, "children" | "className" | "style"> {
  autoplay?: boolean;
  loop?: boolean;
  progress?: number | null;
  reducedMotionProgress?: number;
  /** Loads the animation document. Keep it stable: a new function reloads. */
  source: () => Promise<unknown>;
}

/**
 * A square of decorative Lottie motion, hidden from screen readers.
 *
 * The player and the document load only when it mounts, so neither is in an
 * unrelated route's chunk. For someone who asked for less motion it holds one
 * still frame instead.
 */
export function LottieAnimationControl({
  autoplay = true,
  loop = true,
  progress = null,
  reducedMotionProgress = 0.35,
  source,
  ...props
}: LottieAnimationControlProps) {
  const {reducedMotion} = useCatch();
  const hostRef = useRef<HTMLDivElement>(null);
  const animationRef = useRef<AnimationItem | null>(null);
  const progressRef = useRef(progress);
  progressRef.current = progress;

  useEffect(() => {
    const host = hostRef.current;
    if (!host) return;
    let cancelled = false;
    let animation: AnimationItem | null = null;

    void Promise.all([
      import("lottie-web/build/player/lottie_light"),
      source(),
    ]).then(([{default: lottie}, document]) => {
      if (cancelled) return;
      animation = lottie.loadAnimation({
        autoplay: autoplay && !reducedMotion && progressRef.current === null,
        container: host,
        loop,
        // The player writes into the document it is given.
        animationData: structuredClone(document),
        renderer: "svg",
        rendererSettings: {
          preserveAspectRatio: "xMidYMid slice",
          progressiveLoad: true,
        },
      });
      animationRef.current = animation;
      const showRequestedFrame = () => {
        const requestedProgress = reducedMotion ?
          reducedMotionProgress : progressRef.current;
        if (requestedProgress !== null) {
          // The player places a layer only when its values change after the
          // first frame it draws, so a held still would leave some at the
          // corner. These two frames move every layer first.
          seekToProgress(animation!, 0.25);
          seekToProgress(animation!, 0.5);
          seekToProgress(animation!, requestedProgress);
        }
      };
      // A document given inline is usually ready before a listener can attach.
      if (animation.isLoaded) showRequestedFrame();
      else animation.addEventListener("DOMLoaded", showRequestedFrame);
    }).catch(() => {
      // Decoration: without it the surface around it still says everything.
    });

    return () => {
      cancelled = true;
      if (animationRef.current === animation) animationRef.current = null;
      animation?.destroy();
    };
  }, [autoplay, loop, reducedMotion, reducedMotionProgress, source]);

  useEffect(() => {
    const animation = animationRef.current;
    if (!animation || progress === null || reducedMotion) return;
    seekToProgress(animation, progress);
  }, [progress, reducedMotion]);

  return <div {...props} aria-hidden="true" className={styles.motion} ref={hostRef} />;
}

function seekToProgress(animation: AnimationItem, progress: number) {
  const frames = animation.getDuration(true);
  // The end frame itself is past every layer, so the last one drawn is before it.
  animation.goToAndStop(Math.min(frames * Math.max(0, progress), frames - 1), true);
}
