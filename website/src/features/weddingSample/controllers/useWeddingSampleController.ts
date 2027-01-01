import {useState, useSyncExternalStore} from "react";
import {weddingSampleCopy as copy, type WeddingSampleViewId} from "@content/weddingsSample";
import {
  travelDraftIncomplete,
  withFoodNeedToggled,
  withResponseDraft,
  withTravelDraft,
  type FoodNeed,
  type HouseholdRsvpScreen,
  type ResponseDraft,
  type TravelDraft,
  type TravelKind,
} from "../../householdRsvp/model/householdRsvpModel";
import {giveRoom, householdDrafts, nextMoment, setIdCheck, viewForHash, weddingSampleStart, withReply} from "../model/weddingSampleModel";

const hashListeners = new Set<() => void>();
function subscribeToHash(changed: () => void) {
  hashListeners.add(changed);
  window.addEventListener("hashchange", changed);
  return () => {
    hashListeners.delete(changed);
    window.removeEventListener("hashchange", changed);
  };
}

/** The open view, kept in the address so a page can link to a part of the sample. */
function useSampleView(): [WeddingSampleViewId, (view: WeddingSampleViewId) => void] {
  const view = useSyncExternalStore(subscribeToHash, () => viewForHash(window.location.hash), () => "planner" as const);
  return [view, (next) => {
    // Replaced, not followed: switching views keeps the reader where they are.
    window.history.replaceState(window.history.state, "", `#${next}`);
    hashListeners.forEach((changed) => changed());
  }];
}

/**
 * The sample wedding, held in this page alone. It has no way to send or save:
 * no request, no storage, no file. Closing or restarting it forgets everything.
 */
export function useWeddingSampleController() {
  const [state, setState] = useState(weddingSampleStart);
  const [view, openView] = useSampleView();
  const [drafts, setDrafts] = useState(() => ({...householdDrafts(state.household), messagingConsent: true}));
  const [dirty, setDirty] = useState(false);
  const [submitted, setSubmitted] = useState(false);
  const [idNotice, setIdNotice] = useState("");

  function edit(change: (current: typeof drafts) => typeof drafts) {
    setDrafts(change);
    setDirty(true);
    setSubmitted(false);
  }

  const rsvpScreen: HouseholdRsvpScreen = {
    kind: "ready", view: state.household, drafts: drafts.responses, travelDrafts: drafts.travel, foodDrafts: drafts.food,
    messagingConsent: drafts.messagingConsent, dirty, pending: false, submitted, notice: submitted ? copy.replySaved : "",
  };

  return {
    state,
    view,
    openView,
    advance: () => setState(nextMoment),
    restart: () => {
      const fresh = weddingSampleStart();
      setState(fresh);
      setDrafts({...householdDrafts(fresh.household), messagingConsent: true});
      setDirty(false);
      setSubmitted(false);
      setIdNotice("");
    },
    giveRoom: (partyId: string) => setState((current) => giveRoom(current, partyId)),
    acceptId: (guestId: string) => setState((current) => setIdCheck(current, guestId, "accepted")),
    reply: {
      screen: rsvpScreen,
      setResponse: (guestId: string, functionId: string, patch: Partial<ResponseDraft>) =>
        edit((current) => ({...current, responses: withResponseDraft(current.responses, guestId, functionId, patch)})),
      setTravel: (guestId: string, kind: TravelKind, patch: Partial<TravelDraft>) =>
        edit((current) => ({...current, travel: withTravelDraft(current.travel, guestId, kind, patch)})),
      toggleFoodNeed: (guestId: string, need: FoodNeed) =>
        edit((current) => ({...current, food: withFoodNeedToggled(current.food, guestId, need)})),
      setConsent: (value: boolean) => edit((current) => ({...current, messagingConsent: value})),
      submit: () => {
        // As on the real page, a half-filled journey stays a draft.
        const travel = new Map([...drafts.travel].filter(([, leg]) => !travelDraftIncomplete(leg)));
        setState((current) => withReply(current, {...drafts, travel}));
        setDirty(false);
        setSubmitted(true);
      },
      refresh: () => {
        setDrafts({...householdDrafts(state.household), messagingConsent: state.household.messagingConsentGranted === true});
        setDirty(false);
        setSubmitted(false);
      },
    },
    ids: {
      notice: idNotice,
      /** Adding an ID here takes no photo: it only moves the guest on to being checked. */
      add: (guestId: string) => {
        const name = state.household.members.find((member) => member.guestId === guestId)?.displayName ?? "";
        setState((current) => setIdCheck(current, guestId, "submitted"));
        setIdNotice(copy.idSaved(name));
      },
    },
  };
}

export type WeddingSampleController = ReturnType<typeof useWeddingSampleController>;
