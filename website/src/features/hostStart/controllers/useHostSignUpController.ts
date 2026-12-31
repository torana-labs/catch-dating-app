import {useMutation} from "@tanstack/react-query";
import {useEffect, useEffectEvent, useState, type FormEvent} from "react";
import {hostHomeHref, hostStartCopy, type HostStartFormat} from "../../../content/hostStart";
import type {HostedOrganizerRow} from "../../../shared/firebase/firebaseReadModels";
import {readLocal, signedInHintKey} from "../../account/model/signInModel";
import {useSignInSheetController} from "../../account/controllers/useSignInSheetController";
import {trackSiteCtaClick} from "../../../shared/site/siteTracking";
import {HostStartError} from "../model/hostStartClient";
import {useHostStartClient} from "../model/hostStartClientContext";
import type {SavedDraft} from "../model/newEvent";

export interface HostSignUpDetails {
  readonly brand: string;
  readonly cityId: string | null;
  readonly format: HostStartFormat | null;
}
export type HostSignUpDetailProblems = Partial<Record<keyof HostSignUpDetails, "brandRequired" | "cityRequired" | "formatRequired">>;

/** The organizer the account signs up with: a new one, or the one it already runs. */
interface SignedUpOrganizer {
  readonly organizerId: string;
  readonly name: string;
}

export type HostSignUpStage =
  | {readonly name: "contact"}
  | {readonly name: "checking"}
  | {readonly name: "details"; readonly existing: SignedUpOrganizer | null}
  | {readonly name: "several"; readonly organizers: readonly HostedOrganizerRow[]}
  | {readonly name: "payments"; readonly organizer: SignedUpOrganizer}
  | {readonly name: "event"; readonly organizer: SignedUpOrganizer}
  | {readonly name: "done"; readonly organizer: SignedUpOrganizer; readonly draft: SavedDraft};

const detailProblems = ({brand, cityId, format}: HostSignUpDetails, existing: boolean): HostSignUpDetailProblems => ({
  ...(existing || brand.trim() ? {} : {brand: "brandRequired" as const}),
  ...(existing || cityId ? {} : {cityId: "cityRequired" as const}),
  ...(format ? {} : {format: "formatRequired" as const}),
});

/**
 * Signing up to host on the trial page: the phone code, then the brand, city
 * and format that make the page (workspace.ensure), Razorpay, and a first
 * draft event. Someone already signed in here skips the code; an account that
 * already runs an organizer keeps it and goes on to its next event.
 */
export function useHostSignUpController() {
  const client = useHostStartClient();
  const [stage, setStage] = useState<HostSignUpStage>({name: "contact"});
  const [phone, setPhone] = useState<string | null>(null);
  const [details, setDetails] = useState<HostSignUpDetails>({brand: "", cityId: null, format: null});
  const [problems, setProblems] = useState<HostSignUpDetailProblems>({});
  const [several, setSeveral] = useState(false);

  const opening = useMutation({retry: false, gcTime: 0, mutationFn: async (): Promise<HostSignUpStage> => {
    const caller = await client.commands.caller();
    // Someone signed in another way still confirms a phone: every command asks for one.
    if (!caller?.phoneNumber) return {name: "contact"};
    setPhone(caller.phoneNumber);
    const organizers = await client.organizers(caller.uid);
    setSeveral(organizers.length > 1);
    if (organizers.length > 1) return {name: "several", organizers};
    return {name: "details", existing: organizers[0] ?? null};
  }, onMutate: () => setStage({name: "checking"}), onSuccess: setStage});
  const sheet = useSignInSheetController({onSignedIn: () => opening.mutate()});

  const resume = useEffectEvent(() => {
    // Firebase loads only for someone this browser has seen signed in.
    if (readLocal(signedInHintKey) === "1") opening.mutate();
  });
  useEffect(() => resume(), []);

  const creating = useMutation({retry: false, gcTime: 0, mutationFn: async (): Promise<SignedUpOrganizer> =>
    client.createOrganizer({organizerName: details.brand.trim().replace(/\s+/gu, " ").slice(0, 120), marketId: details.cityId!}),
  onSuccess: (organizer) => {
    trackSiteCtaClick("host_sign_up_page_created", hostHomeHref());
    setStage({name: "payments", organizer});
  }});

  const failure = stage.name === "checking" ? opening.error : stage.name === "details" ? creating.error : null;
  return {
    stage, phone, sheet, details, problems,
    failure: failure ? HostStartError.from(failure) : null,
    pending: opening.isPending || creating.isPending,
    retryOpening: () => opening.mutate(),
    setDetail: <K extends keyof HostSignUpDetails>(key: K, value: HostSignUpDetails[K]) => {
      setDetails((current) => ({...current, [key]: value}));
      setProblems((current) => ({...current, [key]: undefined}));
    },
    submitDetails: (event?: FormEvent) => {
      event?.preventDefault();
      if (stage.name !== "details" || creating.isPending) return;
      const found = detailProblems(details, stage.existing !== null);
      setProblems(found);
      if (Object.keys(found).length > 0) return;
      if (stage.existing) setStage({name: "payments", organizer: stage.existing});
      else creating.mutate();
    },
    chooseOrganizer: ({organizerId, name}: HostedOrganizerRow) => setStage({name: "payments", organizer: {organizerId, name}}),
    toEvent: () => {
      if (stage.name === "payments") setStage({name: "event", organizer: stage.organizer});
    },
    saved: (draft: SavedDraft) => {
      if (stage.name !== "event") return;
      trackSiteCtaClick("host_sign_up_draft_saved", hostHomeHref());
      setStage({name: "done", organizer: stage.organizer, draft});
    },
    /** Reading an event from a link saves into the account's one page. */
    canImport: !several,
  };
}
export type HostSignUpController = ReturnType<typeof useHostSignUpController>;

/** Why a step stopped, in words: the command's own, else the client's problem. */
export function hostStartProblemLines({problem, lines}: HostStartError): readonly string[] {
  if (lines.length) return lines;
  const words = hostStartCopy.problems;
  return [Object.hasOwn(words, problem) ? words[problem as keyof typeof words] : words.failed];
}
