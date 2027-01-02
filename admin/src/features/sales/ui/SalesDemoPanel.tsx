import {monthDayTime, readerTimeZone} from "@catch/web-data/dates";
import {
  CatchButton,
  CatchCheckboxInput,
  CatchEmptyState, CatchErrorState,
  CatchField,
  CatchIndexRow,
  CatchMetaRow,
  CatchMomentField,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import {useSalesDemoPartnerReviewController} from "../controllers/useSalesDemoPartnerReviewController";
import type {SalesDemoPartnerReviewApi} from "../api/salesDemoPartnerReview";
import type {DemoReviewWording} from "../../../shared/domain/salesDemoReview";
import {useCallback, useEffect, useState} from "react";
import {dataMode} from "../../../shared/api/dataMode";
import {selectChoices} from "../model/salesLabels";
import type {DemoBlueprint, DemoCapabilityReview, DemoDisposition,
  DemoFieldMapping, DemoManagementApi, DemoPreviewCopy} from
  "../api/salesDemoManagement";
import type {DemoReadForm, DemoSetupPlanInput} from "../api/salesDemoManagement";
import {useSalesDemoManagementController} from
  "../controllers/useSalesDemoManagementController";
import {brand} from "@catch/brand";

const reviewAreas = [
  ["questionTypes", "Question types"], ["branching", "Branching"],
  ["requiredFields", "Required fields"], ["scoringApproval", "Scoring and approval"],
  ["uploads", "Uploads"],
] as const;
const dispositions: Array<{value: DemoDisposition; label: string}> = [
  {value: "exact", label: "Works the same way"},
  {value: "manual", label: "Needs a manual step"},
  {value: "retained", label: "Keep the existing tool"},
  {value: "unsupported", label: "Not supported"},
];
const demoStates: Record<DemoBlueprint["state"], string> = {
  draft: "Not approved yet", reviewed: "Approved", withdrawn: "Withdrawn",
};
type FormState = {preview: DemoPreviewCopy;
  review: DemoCapabilityReview; mappings: DemoFieldMapping[];
  setupPlan: DemoSetupPlanInput};
function editablePlan(plan: DemoBlueprint["setupPlan"]): DemoSetupPlanInput {
  if (plan?.mode === "template") return {mode: "template",
    requirements: [...plan.requirements], templateId: plan.templateId,
    title: plan.title};
  if (plan?.mode === "imported") return {mode: "imported",
    requirements: [...plan.requirements], form: plan.form};
  return {mode: "manual", requirements: plan?.requirements ??
    [`Go through what they need with the ${brand.name} team before making a form.`]};
}
function emptyForm(organizerName: string): FormState {
  return {preview: {brandName: organizerName.slice(0, 160), headline: "",
    scenario: "", steps: ["", "", ""], retainedTools: [],
    limitations: ["Only an example. No real messages are sent and nobody is let in."],
    cta: "Try the example"},
  review: {questionTypes: "manual", branching: "manual",
    requiredFields: "manual", scoringApproval: "manual", uploads: "retained"},
  mappings: [], setupPlan: editablePlan(undefined)};
}
function lines(values: string[]): string {return values.join("\n");}
function splitLines(value: string): string[] {
  return value.split(/\r?\n/u);
}
function normalizedLines(values: string[]): string[] {
  return values.map((part) => part.trim()).filter(Boolean);
}
function validOrigin(): string | null {
  try {
    const url = new URL(import.meta.env.VITE_ADMIN_PUBLIC_SITE_ORIGIN ??
      brand.web.origin);
    if (!["http:", "https:"].includes(url.protocol) || url.username ||
        url.password || url.pathname !== "/" || url.search || url.hash) {
      return null;
    }
    return url.origin;
  } catch {return null;}
}

/** Mount inside a host detail; the server independently checks adminOwner. */
export function SalesDemoWorkspace({organizerId, organizerName, isAdminOwner,
  currentUserUid, api}: {organizerId: string; organizerName: string;
  isAdminOwner: boolean; currentUserUid: string; api?: DemoManagementApi}) {
  if (!isAdminOwner) return <CatchEmptyState icon="locked" title="Private demo" message="Only the owner can make and share private demos." />;
  if (!api && dataMode() === "sample") return <CatchEmptyState icon="locked" title="Private demo" message="This works only with real records. Sample hosts can't have a demo." />;
  return <OwnerDemoPanel key={`${currentUserUid}:${organizerId}`}
    organizerId={organizerId} organizerName={organizerName}
    currentUserUid={currentUserUid} api={api} />;
}

function OwnerDemoPanel({organizerId, organizerName, currentUserUid, api}: {
  organizerId: string; organizerName: string; currentUserUid: string;
  api?: DemoManagementApi;
}) {
  const controller = useSalesDemoManagementController({isAdminOwner: true,
    actorUid: currentUserUid, organizerId, api});
  const [form, setForm] = useState<FormState>(() => emptyForm(organizerName));
  const [formRevision, setFormRevision] = useState(0);
  const [formBlueprintId, setFormBlueprintId] = useState<string | null>(null);
  const [sharingPending, setSharingPending] = useState(false);
  const reportSharingPending = useCallback((value: boolean) => setSharingPending(value), []);
  const [dirty, setDirty] = useState(false);
  const [contactKind, setContactKind] = useState<"preview" | "email" | "phone">(
    "preview");
  const [contactValue, setContactValue] = useState("");
  const [expiresAt, setExpiresAt] = useState<string | null>(null);
  const [sessionCap, setSessionCap] = useState("1");
  const [copyNotice, setCopyNotice] = useState("");
  const selected = controller.blueprint.data;
  useEffect(() => {
    if (controller.confirmedSave?.blueprintId !== controller.blueprintId) return;
    setFormRevision(controller.confirmedSave.revision);
    setDirty(false);
  }, [controller.confirmedSave, controller.blueprintId]);
  useEffect(() => {
    if (!selected || dirty) return;
    if (controller.confirmedSave?.blueprintId === selected.blueprintId &&
        selected.revision < controller.confirmedSave.revision) return;
    setForm({preview: selected.preview,
      review: selected.formCapabilityReview,
      mappings: selected.fieldMappings, setupPlan: editablePlan(selected.setupPlan)});
    setFormRevision(selected.revision);
    setFormBlueprintId(selected.blueprintId);
  }, [selected, dirty, controller.confirmedSave]);
  const beginNew = () => {
    controller.newBlueprint();
    setForm(emptyForm(organizerName)); setFormRevision(0);
    setFormBlueprintId(null); setDirty(false); setCopyNotice("");
  };
  const selectBlueprint = (item: DemoBlueprint) => {
    controller.loadBlueprint(item.blueprintId);
    setForm({preview: item.preview, review: item.formCapabilityReview,
      mappings: item.fieldMappings, setupPlan: editablePlan(item.setupPlan)});
    setFormRevision(item.revision); setFormBlueprintId(item.blueprintId);
    setDirty(false); setCopyNotice("");
  };
  const edit = (next: FormState) => {setForm(next); setDirty(true);};
  const stale = Boolean(selected && selected.revision !== formRevision &&
    selected.blueprintId === formBlueprintId);
  const active = controller.blueprintId !== null;
  const locked = controller.busy || Boolean(controller.pending) || sharingPending;
  const sourceCurrent = !controller.blueprintExists || (controller.blueprint.isSuccess &&
    !controller.blueprint.isFetching && !controller.blueprint.isError);
  const capabilityReady = controller.capability.isSuccess && !controller.capability.isFetching &&
    !controller.capability.isError && controller.capability.data.enabled === true;
  const previewValid = Boolean(form.preview.brandName.trim() &&
    form.preview.headline.trim() && form.preview.scenario.trim() &&
    form.preview.steps.length === 3 &&
    form.preview.steps.every((step) => step.trim()) &&
    normalizedLines(form.preview.limitations).length);
  const requirements = normalizedLines(form.setupPlan.requirements);
  const templateId = form.setupPlan.mode === "template" ?
    form.setupPlan.templateId : null;
  const setupValid = requirements.length <= 12 &&
    requirements.every((part) => part.length <= 160) &&
    (form.setupPlan.mode === "manual" ? requirements.length > 0 :
      form.setupPlan.mode === "imported" ? true :
      Boolean(templateId && form.setupPlan.title.trim() &&
      controller.capability.data?.templateOptions.some((option) =>
        option.templateId === templateId)));
  const expiryMillis = Date.parse(expiresAt ?? "");
  const expiryValid = Number.isFinite(expiryMillis) &&
    expiryMillis > Date.now() && expiryMillis <= Date.now() + 7 * 86_400_000;
  const save = async () => {
    if (!controller.blueprintId || !capabilityReady || !previewValid || !setupValid ||
        stale || locked || !sourceCurrent || selected?.state === "withdrawn") return;
    await controller.save({blueprintId: controller.blueprintId,
      expectedRevision: formRevision, organizerId, candidateId: null,
      opportunityId: null,
      evidenceRevision: controller.capability.data!.evidenceRevision,
      preview: {...form.preview,
        retainedTools: normalizedLines(form.preview.retainedTools),
        limitations: normalizedLines(form.preview.limitations)},
      formCapabilityReview: form.review,
      fieldMappings: form.mappings,
      setupPlan: form.setupPlan.mode === "manual" ?
        {mode: "manual", requirements} :
        form.setupPlan.mode === "imported" ?
          {mode: "imported", requirements, form: form.setupPlan.form} :
          {mode: "template", requirements, templateId: form.setupPlan.templateId,
            title: form.setupPlan.title.trim()}});
  };
  const issue = async () => {
    if (!selected || selected.state !== "reviewed" || locked || stale ||
        dirty || !sourceCurrent || !expiryValid) return;
    const parsed = expiryMillis;
    const cap = Number(sessionCap);
    if (!Number.isFinite(parsed) || !Number.isInteger(cap) ||
        cap < 1 || cap > 3) return;
    const binding = contactKind === "preview" ? null :
      {kind: contactKind, value: contactValue.trim()};
    await controller.issue({blueprintId: selected.blueprintId,
      blueprintRevision: formRevision, contactBinding: binding,
      expiresAt: new Date(parsed).toISOString(), sessionCap: cap});
    setContactValue("");
  };
  const copyLink = async () => {
    const issued = controller.issuedGrant;
    const origin = validOrigin();
    if (!sourceCurrent || locked || !issued || !origin || !/^[A-Za-z0-9_-]{43}$/u.test(
      issued.grantToken)) return;
    const link = `${origin}/demo/${encodeURIComponent(issued.invitationId)}`+
      `#grant=${issued.grantToken}`;
    try {
      await navigator.clipboard.writeText(link);
      setCopyNotice("Link copied. Send it only to the person it is for.");
    } catch {setCopyNotice("The link could not be copied. Try again.");}
  };

  const small = {variant: "secondary", size: "sm"} as const;
  return <CatchSection title="Private demo" dividers="none">
    <CatchStack gap={28}>
      <CatchStack gap={12}>
        <CatchText tone="secondary" as="p" variant="body-small">Make an example that shows {organizerName || "this host"} how it would work for them. Nothing in it is real: no guests, no messages, no payments, and nothing goes public.</CatchText>
        {controller.capability.isPending ? <CatchText tone="secondary" as="p" variant="body-small">Checking whether demos work here…</CatchText> : null}
        {controller.capability.isError ? <>
          <CatchText tone="secondary" as="p" variant="body-small" role="alert">We couldn't check whether demos work here, so you can't save one yet, and form templates may be missing.</CatchText>
          <CatchButton variant="secondary" label="Try again" onPressed={() => void controller.capability.refetch()} />
        </> : controller.capability.data?.enabled === false ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">Demos are switched off here.</CatchText> : null}
        {controller.error ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">{controller.error}</CatchText> : null}
        {controller.notice ? <CatchText tone="secondary" as="p" variant="body-small" role="status">{controller.notice}</CatchText> : null}
        {controller.pending ? <CatchButton variant="secondary" label="Send it again" onPressed={controller.busy ? null : () => void controller.retry()} /> : null}
        {controller.blueprintExists ? <CatchButton variant="secondary" label="Load the latest" onPressed={controller.busy || controller.blueprint.isFetching ? null :
          () => {void controller.blueprint.refetch(); void controller.capability.refetch();}} /> : null}
        {!sourceCurrent ? <CatchText tone="secondary" as="p" variant="body-small">We are checking that you may open this demo. If it doesn't open, load the latest.</CatchText> : null}
      </CatchStack>
      {sourceCurrent ? <CatchStack gap={12}>
        <CatchSection title="Saved demos" dividers="none"
          {...(controller.blueprintList.isError ? {empty: <CatchErrorState mode="inline" title="Saved demos could not be loaded"
            onRetry={() => void controller.blueprintList.refetch()} />} : {})}>
          {controller.blueprintList.data?.rows.map((item) => <CatchIndexRow key={item.blueprintId} title={item.preview.headline} titleVariant="body-small"
            subtitle={demoStates[item.state]}
            trailing={<CatchButton {...small} label="Open" onPressed={locked ? null : () => selectBlueprint(item)} />} />)}
        </CatchSection>
        <CatchStack gap={8} direction="row" wrap>
          {controller.blueprintList.data?.nextCursor ? <CatchButton {...small} label="Next page of demos" onPressed={locked ? null :
            () => controller.nextBlueprintPage(controller.blueprintList.data!.nextCursor!)} /> : null}
          {controller.blueprintHistory.length ? <CatchButton {...small} label="Previous page of demos" onPressed={locked ? null : controller.previousBlueprintPage} /> : null}
          {controller.blueprintHistory.length > 1 ? <CatchButton {...small} label="First demos" onPressed={locked ? null : controller.firstBlueprintPage} /> : null}
          <CatchButton {...small} label="New demo" onPressed={locked || !capabilityReady ? null : beginNew} />
        </CatchStack>
      </CatchStack> : null}
      {selected ? <SalesDemoPartnerSharePanel key={`${currentUserUid}:${organizerId}:${selected.blueprintId}`}
        actorUid={currentUserUid} organizerId={organizerId} blueprintId={selected.blueprintId} blueprintRevision={selected.revision}
        parentAccessCurrent={selected.state === "reviewed" && controller.blueprint.isSuccess && !controller.blueprint.isFetching &&
          !controller.blueprint.isError && !dirty && !stale && !controller.busy && !controller.pending}
        onPendingChange={reportSharingPending} onLoadWording={(wording) => edit({...form, preview: {...form.preview, ...wording}})} /> : null}
      {active && sourceCurrent ? <>
        <CatchSection title={selected ? "Edit the demo" : "New demo"} dividers="none">
          <CatchStack gap={12}>
            {controller.blueprint.isError ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">This demo could not be loaded. Choose it again from the list.</CatchText> : null}
            {stale ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">Someone changed this demo while you were editing. Look at the latest before you save.</CatchText> : null}
            <BlueprintEditor form={form} edit={edit} templateOptions={controller.capability.data?.templateOptions ?? []}
              readForm={form.setupPlan.mode === "imported" ? form.setupPlan.form :
                selected?.setupPlan?.mode === "imported" ? selected.setupPlan.form : null}
              disabled={locked || selected?.state === "withdrawn"} />
            <CatchStack gap={8} direction="row" wrap>
              <CatchButton label="Save draft" onPressed={locked || !capabilityReady || !previewValid || !setupValid || stale ||
                selected?.state === "withdrawn" || (controller.blueprintExists && !dirty) ? null : () => void save()} />
              {selected?.state === "draft" ? <CatchButton variant="secondary" label="Approve it" onPressed={locked || dirty || stale ? null :
                () => void controller.change("review", selected.blueprintId, formRevision)} /> : null}
              {selected && selected.state !== "withdrawn" ? <CatchButton variant="secondary" label="Withdraw the demo" onPressed={locked || dirty || stale ? null :
                () => void controller.change("withdraw", selected.blueprintId, formRevision)} /> : null}
            </CatchStack>
          </CatchStack>
        </CatchSection>
        {selected?.state === "reviewed" && !dirty ? <CatchSection title="Invite someone" dividers="none">
          <CatchStack gap={12}>
            <CatchText tone="secondary" as="p" variant="body-small">To see and try this demo, they sign in with the email or phone you enter here. Without one, the link shows only a few general words, not this demo.</CatchText>
            <CatchField recipe="select" title="What may they do?" value={contactKind} inputMode={locked ? "inactive" : "editable"}
              onChanged={(value) => setContactKind((value ?? "") as typeof contactKind)}
              {...selectChoices([{value: "preview", label: "See a few general words"}, {value: "email", label: "Try it, with their email"}, {value: "phone", label: "Try it, with their phone"}])} />
            {contactKind !== "preview" ? <CatchField recipe="input" title={contactKind === "email" ? "Their email" : "Their phone, with the country code"}
              keyboardType={contactKind === "email" ? "emailAddress" : "phone"} value={contactValue} onChanged={setContactValue}
              inputMode={locked ? "inactive" : "editable"} /> : null}
            <CatchMomentField label="Ends (at most seven days from now)" value={expiresAt} onChanged={locked ? null : setExpiresAt} />
            {expiresAt && !expiryValid ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">Choose a time in the next seven days.</CatchText> : null}
            {contactKind === "preview" ? null : <CatchField recipe="select" title="How many times they can try it" value={sessionCap} onChanged={(value) => setSessionCap(value ?? "")}
              inputMode={locked ? "inactive" : "editable"}
              {...selectChoices([{value: "1", label: "One"}, {value: "2", label: "Two"}, {value: "3", label: "Three"}])} />}
            <CatchButton label="Make the link" onPressed={locked || !expiryValid || (contactKind !== "preview" && !contactValue.trim()) ? null : () => void issue()} />
          </CatchStack>
        </CatchSection> : null}
        <CatchSection title="Links you made" dividers="none"
          {...(controller.invitationList.isError ? {empty: <CatchErrorState mode="inline" title="The links could not be loaded"
            onRetry={() => void controller.invitationList.refetch()} />} : {})}
          {...(controller.invitationList.isLoading ? {note: "Loading the links…"} :
            controller.invitationList.isError || controller.invitationList.data?.rows.length ? {} :
              {note: selected ? "No one has a link to this demo yet." : "Save and approve this demo, then invite someone."})}>
          {controller.invitationList.data?.rows.map((item) => <CatchIndexRow key={item.invitationId} titleVariant="body-small"
            title={item.revoked ? "Link taken back" : Date.parse(item.expiresAt) <= Date.now() ? "Link that ended" : "Link"}
            subtitle={`Ends ${monthDayTime(item.expiresAt, readerTimeZone)} · tried ${item.sessionCount} of ${item.sessionCap} times`}
            {...(!item.revoked ? {trailing: <CatchButton {...small} label="Take it back" onPressed={locked ? null : () => void controller.revoke(item.invitationId, item.revision)} />} : {})} />)}
        </CatchSection>
        <CatchStack gap={8} direction="row" wrap>
          {controller.invitationList.data?.nextCursor ? <CatchButton {...small} label="Next page of links" onPressed={locked ? null :
            () => controller.nextInvitationPage(controller.invitationList.data!.nextCursor!)} /> : null}
          {controller.invitationHistory.length ? <CatchButton {...small} label="Previous page of links" onPressed={locked ? null : controller.previousInvitationPage} /> : null}
          {controller.invitationHistory.length > 1 ? <CatchButton {...small} label="First links" onPressed={locked ? null : controller.firstInvitationPage} /> : null}
        </CatchStack>
        {controller.issuedGrant ? <CatchText tone="secondary" as="p" variant="body-small" role="status">The link is ready. Copy it now: you can't see it again after you leave this page.</CatchText> : null}
        {controller.issuedGrant && validOrigin() ? <CatchButton variant="secondary" label="Copy the link" onPressed={locked ? null : () => void copyLink()} /> : null}
        {controller.issuedGrant && !validOrigin() ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">
          The link can't be made here, because this page doesn't know the website's address.</CatchText> : null}
        {copyNotice ? <CatchText tone="secondary" as="p" variant="body-small" role="status">{copyNotice}</CatchText> : null}
      </> : null}
    </CatchStack>
  </CatchSection>;
}

/** One line per question of the host's own form, as it will be rebuilt. */
function ReadFormOutline({form}: {form: DemoReadForm}) {
  const questions = form.sections.flatMap((section) => section.questions);
  return <CatchStack gap={4}>
    <CatchText as="p" variant="body">{form.title || "Form without a name"}</CatchText>
    <CatchText as="p" variant="body-small" tone="secondary">
      {questions.length} {questions.length === 1 ? "question" : "questions"} in {form.sections.length}{" "}
      {form.sections.length === 1 ? "section" : "sections"}. It becomes a private draft when the host claims;
      they check every question before publishing.
      {form.conditional ? " Some questions depend on earlier answers; the host rebuilds that logic by hand." : ""}
    </CatchText>
    <CatchStack as="ul" gap={2}>{questions.map((question, index) =>
      <CatchText as="span" variant="body-small" key={index}>
        {question.label} · {question.kind}{question.required ? " · required" : ""}
        {question.options.length ? ` · ${question.options.join(", ")}` : ""}
      </CatchText>)}</CatchStack>
  </CatchStack>;
}

function BlueprintEditor({form, edit, disabled, templateOptions, readForm}: {form: FormState;
  edit: (next: FormState) => void; disabled: boolean;
  templateOptions: Array<{templateId: string; title: string}>;
  /** The host's own form saved on this blueprint, kept while other modes are tried. */
  readForm: DemoReadForm | null}) {
  const setPreview = (patch: Partial<DemoPreviewCopy>) => edit({...form,
    preview: {...form.preview, ...patch}});
  return <CatchStack gap={12}>
    <CatchText as="h4" variant="label-action">After the sample</CatchText>
    <CatchText tone="secondary" as="p" variant="body-small">What happens once they say yes. It never makes a form public, and no example answers end up in a real form.</CatchText>
    <CatchField
      recipe="select"
      title="How their form is made"
      value={form.setupPlan.mode}
      inputMode={disabled ? "inactive" : "editable"}
      {...selectChoices([{value: "manual", label: "By hand, with our team"},
        {value: "template", label: "From one of our templates"},
        ...(readForm ? [{value: "imported", label: "A copy of their own form"}] : [])])}
      onChanged={(value) => edit({...form, setupPlan: (value ?? "") === "template" ?
        {mode: "template", requirements: form.setupPlan.requirements,
          templateId: "", title: ""} :
        value === "imported" && readForm ?
          {mode: "imported", requirements: form.setupPlan.requirements, form: readForm} :
          {mode: "manual", requirements: form.setupPlan.requirements}})}
    />
    {form.setupPlan.mode === "imported" ? <ReadFormOutline form={form.setupPlan.form} /> : null}
    {form.setupPlan.mode === "template" ? <>
      <CatchField
        recipe="select"
        title="Template"
        inputMode={disabled ? "inactive" : "editable"}
        value={form.setupPlan.templateId}
        {...selectChoices([{value: "", label: "Choose a template"},
          ...templateOptions.map((item) => ({value: item.templateId,
            label: item.title}))])}
        onChanged={(templateId) => {
          if (form.setupPlan.mode === "template") edit({...form,
            setupPlan: {...form.setupPlan, templateId: templateId ?? ""}});
        }}
      />
      <CatchField
        recipe="input"
        title="Name of the form"
        inputMode={disabled ? "inactive" : "editable"}
        value={form.setupPlan.title}
        onChanged={(title) => {
          if (form.setupPlan.mode === "template") edit({...form,
            setupPlan: {...form.setupPlan, title}});
        }}
      />
    </> : null}
    <CatchField
      recipe="input"
      title="Steps, one per line"
      maxLines={3}
      inputMode={disabled ? "inactive" : "editable"}
      value={lines(form.setupPlan.requirements)}
      onChanged={(value) => edit({...form, setupPlan: {...form.setupPlan,
        requirements: splitLines(value)}})}
    />
    <CatchText tone="secondary" as="p" variant="body-small">At most twelve steps, 160 characters each. By hand needs at least one.</CatchText>
    <CatchField
      recipe="input"
      title="Their name in the demo"
      value={form.preview.brandName}
      onChanged={(brandName) => setPreview({brandName})}
      inputMode={disabled ? "inactive" : "editable"}
    />
    <CatchField
      recipe="input"
      title="Headline"
      value={form.preview.headline}
      onChanged={(headline) => setPreview({headline})}
      inputMode={disabled ? "inactive" : "editable"}
    />
    <CatchField
      recipe="input"
      title="The story"
      maxLines={2}
      value={form.preview.scenario}
      onChanged={(scenario) => setPreview({scenario})}
      inputMode={disabled ? "inactive" : "editable"}
    />
    {form.preview.steps.map((step, index) => <CatchField
      recipe="input"
      key={index}
      title={`Step ${index + 1}`}
      value={step}
      onChanged={(value) => setPreview({steps: form.preview.steps.map(
        (part, at) => at === index ? value : part)})}
      inputMode={disabled ? "inactive" : "editable"}
    />)}
    <CatchField
      recipe="input"
      title="Tools they keep, one per line"
      maxLines={3}
      value={lines(form.preview.retainedTools)}
      inputMode={disabled ? "inactive" : "editable"}
      onChanged={(value) => setPreview({retainedTools: splitLines(value)})}
    />
    <CatchField
      recipe="input"
      title="What the demo can't do, one per line"
      maxLines={3}
      value={lines(form.preview.limitations)}
      inputMode={disabled ? "inactive" : "editable"}
      onChanged={(value) => setPreview({limitations: splitLines(value)})}
    />
    <CatchField
      recipe="input"
      title="Words on the button"
      value={form.preview.cta}
      onChanged={(cta) => setPreview({cta})}
      inputMode={disabled ? "inactive" : "editable"}
    />
    <CatchText as="h4" variant="label-action">What works in our forms</CatchText>
    {reviewAreas.map(([area, label]) => <CatchField
      recipe="select"
      key={area}
      title={label}
      value={form.review[area]}
      inputMode={disabled ? "inactive" : "editable"}
      {...selectChoices(dispositions)}
      onChanged={(value) => edit({...form,
        review: {...form.review, [area]: (value ?? "") as DemoDisposition}})}
    />)}
    <CatchText as="h4" variant="label-action">Their fields and ours</CatchText>
    {form.mappings.map((mapping, index) => <CatchStack key={index} gap={12}>
      <CatchField recipe="input" title={`Their field ${index + 1}`} value={mapping.sourceField} inputMode={disabled ? "inactive" : "editable"}
        onChanged={(sourceField) => edit({...form, mappings: form.mappings.map((part, at) => at === index ? {...part, sourceField} : part)})} />
      <CatchField recipe="input" title={`Our field ${index + 1} (if there is one)`} value={mapping.catchField ?? ""} inputMode={disabled ? "inactive" : "editable"}
        onChanged={(catchField) => edit({...form, mappings: form.mappings.map((part, at) => at === index ? {...part, catchField: catchField || null} : part)})} />
      <CatchField recipe="select" title={`How field ${index + 1} carries over`} value={mapping.disposition} inputMode={disabled ? "inactive" : "editable"}
        {...selectChoices(dispositions)}
        onChanged={(value) => edit({...form, mappings: form.mappings.map((part, at) => at === index ? {...part, disposition: (value ?? "") as DemoDisposition} : part)})} />
      <CatchButton variant="secondary" label="Remove this field" onPressed={disabled ? null : () => edit({...form, mappings: form.mappings.filter((_, at) => at !== index)})} />
    </CatchStack>)}
    <CatchButton variant="secondary" label="Add a field" onPressed={disabled || form.mappings.length >= 30 ? null : () => edit({...form,
      mappings: [...form.mappings, {sourceField: "", catchField: null, disposition: "manual"}]})} />
  </CatchStack>;
}

function SalesDemoPartnerSharePanel(props: {actorUid: string; organizerId: string; blueprintId: string;
  blueprintRevision: number; parentAccessCurrent: boolean; onPendingChange: (pending: boolean) => void;
  onLoadWording: (wording: DemoReviewWording) => void; api?: SalesDemoPartnerReviewApi}) {
  const c = useSalesDemoPartnerReviewController(props); const operationPending = useAdminOperationPending();
  const [reviewKey, setReviewKey] = useState<string | null>(null); const [expires, setExpires] = useState<string | null>(null);
  const {onPendingChange} = props;
  useEffect(() => {onPendingChange(c.busy || !!c.ticket);}, [c.busy, c.ticket, onPendingChange]);
  useEffect(() => () => {onPendingChange(false);}, [onPendingChange]);
  const value = c.data;
  // The server refuses when there is no accepted partner or reviewed preview. Any other failure is only a failed read.
  const refused = /^(?:functions\/)?(?:failed-precondition|permission-denied|not-found)$/u.test(String((c.query.error as {code?: unknown} | null)?.code));
  const key = value ? `${value.blueprintId}:${value.blueprintRevision}:${value.previewHash}:${value.partnerUid}:${value.assignmentRevision}:${value.sharingRevision}` : null;
  const expiry = Date.parse(expires ?? "");
  const expiryValid = value && Number.isFinite(expiry) && expiry > Date.now() && expiry <= Date.parse(value.maximumExpiresAt);
  const blocked = operationPending || c.busy || !!c.ticket;
  if (!props.parentAccessCurrent) return null;
  const small = {variant: "secondary", size: "sm"} as const;
  return <CatchSection title="Show it to their referral partner" dividers="none">
    <CatchStack gap={12}>
      <CatchText tone="secondary" as="p" variant="body-small">The partner can't see this demo until you share it here. Check who it goes to and every word first.</CatchText>
      {c.error ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">{c.error}</CatchText> : null}
      {c.notice ? <CatchText tone="secondary" as="p" variant="body-small" role="status">{c.notice}</CatchText> : null}
      <CatchButton variant="secondary" label="Check the partner again" onPressed={operationPending || c.busy ? null : () => void c.refresh()} />
      {c.ticket ? <CatchButton variant="secondary" label="Send it again" onPressed={operationPending || c.busy || !value ? null : () => void c.retry()} /> : null}
      {!value ? refused ? <CatchEmptyState icon="locked" title="You can share it once a partner has accepted this host and the demo is approved." /> :
        c.query.isError ? <CatchErrorState mode="inline" title="This could not be loaded"
          onRetry={operationPending || c.busy ? null : () => void c.refresh()} /> :
          <CatchText as="p" variant="body-small" role="status">Checking who the partner is…</CatchText> : <>
        <CatchMetaRow columns={2} entries={[
          {label: "Partner's account", value: value.partnerUid},
          
          {label: "Can they see it?", value: value.sharingCurrent && value.expiresAt ? `Yes, until ${monthDayTime(value.expiresAt, readerTimeZone)}` : "No"},
        ]} />
        <CatchText as="h3" variant="title-row">{value.preview.headline}</CatchText>
        <CatchText tone="secondary" as="p" variant="body-small">{value.preview.scenario}</CatchText>
        {value.preview.steps.map((step, i) => <CatchText tone="secondary" as="p" variant="body-small" key={i}>{i + 1}. {step}</CatchText>)}
        {value.preview.retainedTools.map((tool, i) => <CatchText tone="secondary" as="p" variant="body-small" key={i}>Keep: {tool}</CatchText>)}
        {value.preview.limitations.map((limit, i) => <CatchText tone="secondary" as="p" variant="body-small" key={i}>{limit}</CatchText>)}
        <CatchText tone="secondary" as="p" variant="body-small">{value.preview.cta}</CatchText>
        <CatchMomentField label="Share until" value={expires}
          onChanged={blocked ? null : (v) => {setExpires(v); setReviewKey(null);}} />
        <CatchText tone="secondary" as="p" variant="body-small">At the latest {monthDayTime(value.maximumExpiresAt, readerTimeZone)}. They can only look and suggest words; they can't invite the host or change anything.</CatchText>
        <CatchCheckboxInput label="I checked every word and that this is the right partner" value={!!key && reviewKey === key}
          onChanged={blocked ? null : (checked) => setReviewKey(checked ? key : null)} />
        <CatchStack gap={8} direction="row" wrap>
          <CatchButton label="Share it" onPressed={blocked || !key || reviewKey !== key || !expires || !expiryValid ? null : () => {
            setReviewKey(null); void c.share("share", expires);}} />
          <CatchButton variant="secondary" label="Stop sharing" onPressed={blocked || value.sharingState === "none" || !key || reviewKey !== key ? null : () => {
            setReviewKey(null); void c.share("withdraw", null);}} />
        </CatchStack>
        {value.proposedWording ? <>
          <CatchText as="h3" variant="title-row">Words the partner suggests</CatchText>
          <CatchText tone="secondary" as="p" variant="body-small">{value.proposedWording.headline}</CatchText>
          <CatchText tone="secondary" as="p" variant="body-small">{value.proposedWording.scenario}</CatchText>
          <CatchText tone="secondary" as="p" variant="body-small">{value.proposedWording.cta}</CatchText>
          <CatchButton variant="secondary" label="Use these words in the demo" onPressed={blocked ? null : () => props.onLoadWording(value.proposedWording!)} />
          <CatchText tone="secondary" as="p" variant="body-small">This only fills them in above. Save and approve the demo, then share it again.</CatchText>
        </> : null}
      </>}
    </CatchStack>
  </CatchSection>;
}
