import {useCallback, useEffect, useRef} from "react";
import {websiteCities} from "@content/markets";
import {trackTryItStep, type TryItStep} from "../../../shared/analytics/analytics";
import {readCityChoice} from "../../marketing/model/cityChoice";
import type {TryItToolKind} from "../model/tryItModel";

/** Which of the steps a tool's own state shows it has reached. The code sent and the claim are pressed or seen in its view. */
export interface TryItProgress {
  /** The visitor gave the tool something: typed, picked or chose a file. */
  readonly started: boolean;
  /** The account step is up and no phone is confirmed yet. */
  readonly phoneAsked: boolean;
  readonly resultShown: boolean;
  /** Only where the claim is a state of the tool, not a link it shows. */
  readonly claimed?: boolean;
}

export type RecordTryItStep = (step: TryItStep) => void;

/**
 * Records a try-it tool's steps (`trackTryItStep`), each at most once for
 * as long as the tool is on the page, after the visitor's analytics choice:
 * a step reached before that choice records with the next one reached. The
 * city is the one picked in the tool, else the one chosen on the site.
 * Returns the recorder for the steps the view sees.
 */
export function useTryItSteps(tool: TryItToolKind, progress: TryItProgress, cityId: string | null): RecordTryItStep {
  const recorded = useRef(new Set<TryItStep>());
  const record = useCallback<RecordTryItStep>((step) => {
    if (recorded.current.has(step)) return;
    const city = websiteCities.find((item) => item.id === cityId)?.slug ?? readCityChoice()?.slug ?? null;
    if (trackTryItStep(step, tool, city)) recorded.current.add(step);
  }, [tool, cityId]);
  const {started, phoneAsked, resultShown, claimed = false} = progress;
  useEffect(() => {
    if (started) record("started");
    if (phoneAsked) record("phone_asked");
    if (resultShown) record("result_shown");
    if (claimed) record("claimed");
  }, [started, phoneAsked, resultShown, claimed, record]);
  return record;
}
