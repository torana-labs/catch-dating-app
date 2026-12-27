import {brand} from "@catch/brand";
import {
  CatchBadge,
  CatchButton,
  CatchCheckboxInput,
  CatchDialog,
  CatchField,
  CatchStack,
  CatchIndexRow,
  CatchSection,
  CatchSheet,
  CatchWorkspaceHeader,
  type CatchBadgeTone,
} from "@catch/web-ui";
import {useState} from "react";
import {launchMarkets} from "../../../shared/config/launchMarkets";
import type {SupplyIntakePolicy} from "../api/supplyIntakePolicyRepository";
import type {ListingProgramController} from "../controllers/useListingProgramController";
import type {SupplyIntakePolicyController} from "../controllers/useSupplyIntakePolicyController";
import type {AiFallbackTestController} from "../controllers/useAiFallbackTestController";
import {nominatorSender, type SupplyNominatorController} from "../controllers/useSupplyNominatorController";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {adminPhoneFieldCopy} from "../../../shared/ui/phoneFieldCopy";

export type IntakePoliciesModel = Pick<SupplyIntakePolicyController, "policies" | "decide" | "isDeciding"> & {
  isLoading: boolean;
  loadFailed: boolean;
  retry?: () => void;
};
export type IntakeListingProgramModel = Pick<ListingProgramController, "program" | "setPaused" | "isFlipping" | "report" |
  "countWithoutFormat" | "isCounting"> & {
  isLoading: boolean;
  loadFailed: boolean;
  retry?: () => void;
};
export type IntakeNominatorsModel = Pick<SupplyNominatorController, "nominators" | "myUid" | "save" | "isSaving"> & {
  isLoading: boolean;
  loadFailed: boolean;
  retry?: () => void;
};

export type IntakeAiTestModel = Pick<AiFallbackTestController, "run" | "running" | "lastResult">;

type Decision = "accept" | "hold" | "reject";
type Role = "associate" | "partner";
type Channel = "whatsapp" | "instagram";

const checklistItems: Array<[string, string]> = [
  ["requiredInputsReviewed", `I have read what this lets ${brand.name} do and its limits`],
  ["costAndSafetyReviewed", "The cost and safety limits are acceptable"],
  ["implementationOwnerReviewed", "An engineer will switch it on in a reviewed change"],
  ["behaviorStillDisabledAcknowledged", "Nothing turns on until that change ships"],
];
const roles: Array<{value: Role; label: string}> = [
  {value: "associate", label: "Sales associate (staff)"},
  {value: "partner", label: "Partner"},
];
const channels: Array<{value: Channel; label: string}> = [
  {value: "whatsapp", label: "WhatsApp"},
  {value: "instagram", label: "Instagram"},
];
const cities = [{value: "", label: "No default city"},
  ...launchMarkets.map((market) => ({value: market.publicPageCitySlug, label: market.cityName}))];
const HANDLE = /^[a-z0-9._]{1,30}$/u;

/** Stands where a list would be when it did not load. */
const failedRow = (title: string, retry: (() => void) | undefined) => (
  <CatchIndexRow title={title} titleVariant="body-small" action={retry ? {label: "Try again", onPressed: retry} : undefined} />
);

function policyState(policy: SupplyIntakePolicy): [string, CatchBadgeTone] {
  if (policy.enabled && policy.configCitesDecision) return ["On", "success"];
  if (policy.decision?.decisionStatus === "accepted") return ["Accepted, not switched on yet", "success"];
  if (policy.decision?.decisionStatus === "held") return ["On hold", "warning"];
  if (policy.decision?.decisionStatus === "rejected") return ["Rejected", "neutral"];
  return ["Off, waiting for a decision", "warning"];
}

/** A pasted "@Name.Here" or profile link, as the lowercase username the backend stores. */
function instagramUsername(value: string): string {
  return value.trim().replace(/^(?:https?:\/\/)?(?:www\.)?instagram\.com\//iu, "").replace(/^@/u, "")
    .replace(/[/?#].*$/u, "").toLowerCase();
}

/** Recording a decision never switches anything on; the policy file must cite it in a reviewed change. */
function PolicyDecision({policy, model, onClose}: {
  policy: SupplyIntakePolicy;
  model: IntakePoliciesModel;
  onClose: () => void;
}) {
  const [checked, setChecked] = useState<Record<string, boolean>>({});
  const [note, setNote] = useState("");
  const complete = checklistItems.every(([key]) => checked[key]);
  const noted = note.trim().length >= 10;
  const decide = async (decision: Decision) => {
    const done = await model.decide({gapId: policy.gapId, decision, note: note.trim(),
      checklist: Object.fromEntries(checklistItems.map(([key]) => [key, decision === "accept" || checked[key] === true])) as never});
    if (done) onClose();
  };
  return (
    <CatchDialog
      open
      onClose={onClose}
      title={policy.label}
      message={`${policy.enables} Accepting switches nothing on: a reviewed change that cites this decision does.`}
      confirm={{label: "Accept", onPressed: complete && noted && !model.isDeciding ? () => void decide("accept") : null}}
      cancel={{label: "Cancel", onPressed: onClose}}
    >
      <CatchStack gap={12}>
        {checklistItems.map(([key, label]) => <CatchCheckboxInput key={key} label={label} value={checked[key] === true}
          onChanged={(value) => setChecked((current) => ({...current, [key]: value}))} />)}
        <CatchField recipe="input" title="Decision note" maxLines={3} maxLength={1000} value={note} onChanged={setNote}
          helperText="Why, in at least ten characters." />
        <CatchStack gap={8} direction="row">
          <CatchButton label="Hold" variant="secondary" size="sm"
            onPressed={noted && !model.isDeciding ? () => void decide("hold") : null} />
          <CatchButton label="Reject" variant="secondary" size="sm"
            onPressed={noted && !model.isDeciding ? () => void decide("reject") : null} />
        </CatchStack>
      </CatchStack>
    </CatchDialog>
  );
}

/** Pausing needs a reason, which the refusal repeats to whoever nominates or approves next. */
function PauseDialog({model, onClose}: {model: IntakeListingProgramModel; onClose: () => void}) {
  const pausing = model.program?.paused !== true;
  const [reason, setReason] = useState("");
  const ready = reason.trim().length >= 10 && !model.isFlipping;
  const flip = async () => {
    if (await model.setPaused(pausing, reason.trim())) onClose();
  };
  return (
    <CatchDialog
      open
      onClose={onClose}
      title={pausing ? "Pause programmatic listings" : "Resume programmatic listings"}
      message={pausing ?
        `Nominations are refused, and so is approving any listing ${brand.name} sourced (a nomination or discovery). Pages already live stay up. Organizers' own submissions are unaffected.` :
        "Nominations and their approvals work again. Only the owner can resume."}
      confirm={{label: pausing ? "Pause" : "Resume", onPressed: ready ? () => void flip() : null}}
      cancel={{label: "Cancel", onPressed: onClose}}
    >
      <CatchField recipe="input" title="Reason" maxLines={3} maxLength={500} value={reason} onChanged={setReason}
        helperText="Shown with every refusal while paused. At least ten characters." />
    </CatchDialog>
  );
}

function ListingProgramSection({model, onFlip}: {model: IntakeListingProgramModel; onFlip: () => void}) {
  const program = model.program;
  const report = model.report;
  return (
    <CatchSection title="Programmatic listings" container="tile" note={model.isLoading ? "Loading…" : undefined}>
      {model.loadFailed ? failedRow("The switch could not be loaded", model.retry) : null}
      {program ? <CatchIndexRow title={program.paused ? "Paused" : "Running"} titleVariant="body-small"
        subtitle={program.paused ? `Nominations and approvals of listings ${brand.name} sourced are refused.${program.reason ? ` Reason: ${program.reason}` : ""}` :
          `Nominations and approvals of listings ${brand.name} sourced go through. Approvals suggest the ${program.defaultCohortId} cohort.`}
        footer={<CatchBadge recipe="status" tone={program.paused ? "danger" : "success"} label={program.paused ? "Paused" : "Running"} />}
        trailing={<CatchButton label={program.paused ? "Resume" : "Pause"} variant="secondary" size="sm" onPressed={onFlip} />} /> : null}
      <CatchIndexRow title="Live organizers without a format" titleVariant="body-small"
        subtitle={report ? `${report.withoutFormat} of ${report.live} live organizers list no format the city pages count.` +
          (report.truncated ? " Only the first ones were read." : "") :
          "They count toward no city-by-format page. Counts only; no names."}
        trailing={<CatchButton label={model.isCounting ? "Counting" : report ? "Count again" : "Count"} variant="secondary" size="sm"
          onPressed={model.isCounting ? null : () => void model.countWithoutFormat()} />} />
      {report?.cities.map((city) => <CatchIndexRow key={city.citySlug} title={city.citySlug} titleVariant="body-small"
        subtitle={`${city.live} live · ${city.withFormat} with a format`}
        trailing={`${city.withoutFormat} without`} />)}
    </CatchSection>
  );
}

/** The add-someone sheet. Re-entering a number or username changes or switches off that nominator. */
function NominatorSheet({model, onClose}: {model: IntakeNominatorsModel; onClose: () => void}) {
  const [channel, setChannel] = useState<Channel>("whatsapp");
  const [phone, setPhone] = useState("");
  const [handle, setHandle] = useState("");
  const [displayName, setDisplayName] = useState("");
  const [uid, setUid] = useState("");
  const [role, setRole] = useState<Role>("associate");
  const [city, setCity] = useState("mumbai");
  const [active, setActive] = useState(true);
  const phoneE164 = catchPhoneE164(phone, "IN");
  const instagramHandle = instagramUsername(handle);
  const endpoint = channel === "whatsapp" ?
    (phoneE164 ? {phoneE164} : null) :
    (HANDLE.test(instagramHandle) ? {instagramHandle} : null);
  const ready = endpoint !== null && displayName.trim().length > 0 && /^[A-Za-z0-9_-]{1,128}$/u.test(uid.trim());
  const submit = async () => {
    if (!ready) return;
    const done = await model.save({...endpoint, uid: uid.trim(), role, displayName: displayName.trim(),
      defaultMarket: city || null, active});
    if (done) onClose();
  };
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title="Add someone who can nominate" subtitle="Intake settings"
      footer={<CatchButton label={model.isSaving ? "Saving" : "Save"} onPressed={ready && !model.isSaving ? () => void submit() : null} />}>
      <CatchStack gap={12}>
        <CatchField recipe="select" title={`They message ${brand.name} on`} value={channel}
          values={channels.map((entry) => entry.value)}
          itemLabelBuilder={(value) => channels.find((entry) => entry.value === value)?.label ?? value}
          onChanged={(value) => setChannel((value ?? "whatsapp") as Channel)} />
        {channel === "whatsapp" ?
          <CatchField recipe="phone" copy={adminPhoneFieldCopy} countryCode="IN" title="WhatsApp number" value={phone} onChanged={setPhone}
            helperText="Re-enter a number to change or switch it off." /> :
          <CatchField recipe="input" title="Instagram username" maxLength={80} value={handle} onChanged={setHandle}
            helperText="Their username or profile link. Re-enter a username to change or switch it off." />}
        <CatchField recipe="input" title="Name" maxLength={80} value={displayName} onChanged={setDisplayName} />
        <CatchField recipe="select" title="Role" value={role} values={roles.map((entry) => entry.value)}
          itemLabelBuilder={(value) => roles.find((entry) => entry.value === value)?.label ?? value}
          onChanged={(value) => setRole((value ?? "associate") as Role)} />
        <CatchField recipe="select" title="City their nominations default to" value={city} values={cities.map((entry) => entry.value)}
          itemLabelBuilder={(value) => cities.find((entry) => entry.value === value)?.label ?? value}
          onChanged={(value) => setCity(value ?? "")} />
        <CatchField recipe="input" title={`${brand.name} account id`} maxLength={128} value={uid} onChanged={setUid}
          helperText="The staff or partner account their nominations are credited to." />
        {model.myUid ? <CatchButton label="Use my account" variant="secondary" size="sm"
          onPressed={() => setUid(model.myUid ?? "")} /> : null}
        <CatchField onChanged={setActive} recipe="toggle" title="Can nominate" value={active} />
      </CatchStack>
    </CatchSheet>
  );
}

/**
 * Settings → Intake: the programmatic listings pause switch, what Intake may
 * do on its own, its limits, who can nominate by message, and the launch
 * cities. Anyone else who messages Catch reaches Support, not Intake.
 */
export function IntakeSettingsWorkspace({program, policies, nominators, aiTest}: {
  program: IntakeListingProgramModel;
  policies: IntakePoliciesModel;
  nominators: IntakeNominatorsModel;
  /** The try-it AI fallback's live sign-in test; absent in stories. */
  aiTest?: IntakeAiTestModel;
}) {
  const [deciding, setDeciding] = useState<SupplyIntakePolicy | null>(null);
  const [adding, setAdding] = useState(false);
  const [flipping, setFlipping] = useState(false);
  const limits = policies.policies.flatMap((policy) => policy.limits);
  return (
    <>
      <CatchWorkspaceHeader title="Intake" kicker="Settings" />
      <CatchStack gap={28}>
        <ListingProgramSection model={program} onFlip={() => setFlipping(true)} />
        <CatchSection title="What Intake does on its own" container="tile"
          note={policies.loadFailed ? undefined : policies.isLoading ? "Loading…" : "Off until you decide"}>
          {policies.loadFailed ? failedRow("What Intake does could not be loaded", policies.retry) : null}
          {policies.policies.map((policy) => {
            const [label, tone] = policyState(policy);
            return <CatchIndexRow key={policy.gapId} title={policy.label} titleVariant="body-small"
              subtitle={policy.decision?.note ? `${policy.enables} Last decision: ${policy.decision.note}` : policy.enables}
              footer={<CatchBadge recipe="status" tone={tone} label={label} />}
              trailing={<CatchButton label="Decide" variant="secondary" size="sm" onPressed={() => setDeciding(policy)} />} />;
          })}
        </CatchSection>
        {aiTest ? (
          <CatchSection title="AI reading for try-it imports" container="tile"
            note="Reads a link a visitor pastes when the usual reader cannot. A test sends one fixed, fictional request and counts against the monthly cap.">
            <CatchIndexRow title="Check sign-in" titleVariant="body-small"
              subtitle={aiTest.lastResult?.from === "signIn" ? aiTest.lastResult.text : "Checks the federation settings and exchanges a token. Spends nothing."}
              trailing={<CatchButton label="Check sign-in" variant="secondary" size="sm" status={aiTest.running === "signIn" ? "loading" : undefined}
                onPressed={aiTest.running === "liveCall" ? null : () => void aiTest.run(true)} />} />
            <CatchIndexRow title="Make one live call" titleVariant="body-small"
              subtitle={aiTest.lastResult?.from === "liveCall" ? aiTest.lastResult.text : "A real model call through the same path visitors use. Up to 5 a day."}
              trailing={<CatchButton label="Run test call" variant="secondary" size="sm" status={aiTest.running === "liveCall" ? "loading" : undefined}
                onPressed={aiTest.running === "signIn" ? null : () => void aiTest.run(false)} />} />
          </CatchSection>
        ) : null}
        {limits.length || policies.loadFailed ? (
          <CatchSection title="Limits" container="tile">
            {policies.loadFailed ? failedRow("Limits could not be loaded", policies.retry) : null}
            {limits.map((limit) => <CatchIndexRow key={limit.label} title={limit.label} titleVariant="body-small"
              trailing={String(limit.value)} />)}
          </CatchSection>
        ) : null}
        <CatchSection title="Who can nominate" count={nominators.loadFailed || nominators.isLoading ? undefined : nominators.nominators.length}
          action={{label: "Add someone", onPressed: () => setAdding(true)}}
          note={nominators.isLoading ? "Loading…" : undefined}
          empty={<CatchIndexRow title="Nobody can nominate by message yet." />}>
          {nominators.loadFailed ? failedRow("Who can nominate could not be loaded", nominators.retry) : null}
          {nominators.nominators.map((nominator) => <CatchIndexRow key={nominator.nominatorId}
            title={nominator.displayName} titleVariant="body-small"
            subtitle={[nominator.role === "associate" ? "Sales associate" : "Partner", nominator.defaultMarket,
              nominatorSender(nominator).replace(/^the /u, "")].filter(Boolean).join(" · ")}
            trailing={<CatchBadge recipe="status" tone={nominator.active ? "success" : "neutral"}
              label={nominator.active ? "Can nominate" : "Switched off"} />} />)}
          <CatchIndexRow title="Messages from anyone else" titleVariant="body-small" subtitle="Go to Support, not to Intake" />
        </CatchSection>
        <CatchSection title="Launch cities" note={'Nominations elsewhere wait as "Outside launch cities"'} dividers="none">
          <CatchStack gap={8} direction="row">
            {launchMarkets.map((market) => <CatchBadge key={market.publicPageCitySlug} recipe="status" tone="neutral" label={market.cityName} />)}
          </CatchStack>
        </CatchSection>
      </CatchStack>
      {deciding ? <PolicyDecision policy={deciding} model={policies} onClose={() => setDeciding(null)} /> : null}
      {adding ? <NominatorSheet model={nominators} onClose={() => setAdding(false)} /> : null}
      {flipping && program.program ? <PauseDialog model={program} onClose={() => setFlipping(false)} /> : null}
    </>
  );
}
