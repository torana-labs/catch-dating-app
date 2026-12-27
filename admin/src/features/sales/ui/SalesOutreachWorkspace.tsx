import {
  CatchButton, CatchEmptyState, CatchField, CatchIndexRow, CatchStack, CatchText, CatchSection, CatchSheet,
} from "@catch/web-ui";
import {useState} from "react";
import type {SalesInHandOutreach, SalesOutreachPolicy, SalesOutreachStatus, SalesOutreachTemplate,
  SalesUnconfirmedOutreach} from "../api/salesRepository";
import {selectChoices} from "../model/salesLabels";
import type {OutreachNotSentReason, SalesOutreachController} from "../controllers/useSalesOutreachController";
import {salesMessageText, salesRecipientLabel} from "./salesMessageText";

const notSentLabels: Record<OutreachNotSentReason, string> = {
  recipient_unavailable: "Couldn't reach them",
  already_in_conversation: "Already talking to them",
  account_restricted: "Our account is restricted",
  wording_rejected: "The wording needs a change",
  other: "Something else",
};

/** "12 of 20 new conversations today · 30 waiting · 2 out with senders · 1 to check". */
export function outreachStatusLine(status: SalesOutreachStatus): string {
  const queue = [`${status.waiting} waiting`, ...(status.leased ? [`${status.leased} out with senders`] : []),
    ...(status.unconfirmed?.count ? [`${status.unconfirmed.count} to check`] : [])];
  if (!status.quota) return ["No daily limit is set, so nothing is handed out", ...queue].join(" · ");
  return [`${status.quota.used} of ${status.quota.cap} new conversations today`, ...queue].join(" · ");
}

function recipientLine(item: SalesInHandOutreach): string {
  return [salesRecipientLabel(item.channel, item.channel === "instagram_dm" ? item.instagramHandle : item.email),
    item.newThread === undefined ? null : item.newThread ? "new conversation" : "follow-up"].filter(Boolean).join(" · ");
}

/** One message in hand: copy it, send it from the account's own app, then say what happened. */
function OutreachItemRow({controller, item}: {controller: SalesOutreachController; item: SalesInHandOutreach}) {
  const [reason, setReason] = useState<OutreachNotSentReason | null>(null);
  const [copied, setCopied] = useState(false);
  const {subject, text} = item;
  const copy = async () => {
    await navigator.clipboard.writeText(subject ? `${subject}\n\n${text}` : text ?? "");
    setCopied(true);
  };
  return (
    <CatchSection title={item.organizerName || "Host"} dividers="none">
      <CatchStack gap={16}>
        {text === undefined ? <CatchText as="p" variant="body" role="alert">
          Don't send this one. It changed after you took it. If it already went out, mark it sent.</CatchText> : <>
          <CatchText as="p" variant="body-small" tone="secondary">{recipientLine(item)}</CatchText>
          {subject ? <CatchText as="p" variant="body-small" tone="secondary">Subject: {subject}</CatchText> : null}
          {salesMessageText(text)}
        </>}
        <CatchStack direction="row" gap={8} wrap>
          {text === undefined ? null : <CatchButton label={copied ? "Copied" : "Copy message"} variant="secondary" size="sm" onPressed={() => void copy()} />}
          <CatchButton label="I sent it" size="sm"
            onPressed={controller.isSaving ? null : () => void controller.report(item, "sent")} />
        </CatchStack>
        <CatchField recipe="select" title="Didn't send it?" value={reason ?? ""}
          onChanged={(value) => setReason(value ? value as OutreachNotSentReason : null)}
          {...selectChoices([{value: "", label: "Pick why"}, ...(Object.entries(notSentLabels) as Array<[OutreachNotSentReason, string]>)
            .map(([value, label]) => ({value, label}))])} />
        {reason ? <CatchButton label="Mark not sent" variant="secondary" size="sm"
          onPressed={controller.isSaving ? null : () => void controller.report(item, "not_sent", reason)} /> : null}
      </CatchStack>
    </CatchSection>
  );
}

function UnconfirmedOutreachRow({controller, item}: {controller: SalesOutreachController; item: SalesUnconfirmedOutreach}) {
  const settle = (outcome: "sent" | "not_sent" | "send_again") =>
    controller.isSaving ? null : () => void controller.settle(item, outcome);
  const where = item.channel === "email" ? "Email" : `Instagram${item.instagramHandle ? ` @${item.instagramHandle}` : ""}`;
  const when = item.leasedAt ? ` · handed out ${new Date(item.leasedAt).toLocaleString("en-US", {dateStyle: "medium", timeStyle: "short"})}` : "";
  return (
    <CatchSection title={item.organizerName || "Host"} container="tile">
      <CatchStack gap={12}>
        <CatchText as="p" variant="body">Was this message sent?</CatchText>
        <CatchText as="p" variant="body-small" tone="secondary">{`${where}${when}`}</CatchText>
        <CatchText as="p" variant="body-small" tone="secondary">
          The sender didn't report back, so it may have gone out. Look at the conversation before you choose. Nothing else goes
          to this host until you do.
        </CatchText>
        <CatchButton label="It was sent" size="sm" onPressed={settle("sent")} />
        <CatchButton label="It wasn't, send it again" variant="secondary" size="sm" onPressed={settle("send_again")} />
        <CatchButton label="It wasn't, don't send it" variant="secondary" size="sm" onPressed={settle("not_sent")} />
      </CatchStack>
    </CatchSection>
  );
}

function number(value: string): number {
  return value.trim() === "" ? Number.NaN : Number(value);
}

function OutreachPolicySheet({controller, onClose}: {controller: SalesOutreachController; onClose: () => void}) {
  const current = controller.status.data?.policy;
  const [timeZone, setTimeZone] = useState(current?.timeZone ?? "Asia/Kolkata");
  const [rampStartsOn, setRampStartsOn] = useState(current?.rampStartsOn ?? new Date().toISOString().slice(0, 10));
  const [starting, setStarting] = useState(String(current?.startingDailyCap ?? ""));
  const [weekly, setWeekly] = useState(String(current?.weeklyIncrease ?? ""));
  const [maximum, setMaximum] = useState(String(current?.maximumDailyCap ?? ""));
  const [followUp, setFollowUp] = useState(String(current?.followUpDays ?? ""));
  const [problem, setProblem] = useState("");
  const save = async () => {
    const policy: SalesOutreachPolicy = {timeZone: timeZone.trim(), rampStartsOn, startingDailyCap: number(starting),
      weeklyIncrease: number(weekly), maximumDailyCap: number(maximum), followUpDays: number(followUp)};
    const counts = [policy.startingDailyCap, policy.weeklyIncrease, policy.maximumDailyCap, policy.followUpDays];
    if (counts.some((value) => !Number.isInteger(value) || value < 0)) {
      setProblem("Enter whole numbers of zero or more."); return;
    }
    if (policy.maximumDailyCap < policy.startingDailyCap) {
      setProblem("The most per day can't be lower than the starting limit."); return;
    }
    setProblem("");
    if (await controller.saveOutreachPolicy(policy)) onClose();
  };
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title="Daily outreach limits" subtitle="Settings · Sales · Owner"
      footer={<CatchButton fullWidth label="Save limits" onPressed={controller.isSaving ? null : () => void save()} />}>
      <CatchStack gap={16}>
        <CatchText as="p" variant="body-small" tone="secondary">
          The limit counts new conversations a day. It starts low and rises each week up to the most per day.
        </CatchText>
        <CatchField recipe="input" title="Time zone" value={timeZone} onChanged={setTimeZone} inputHint="Asia/Kolkata" />
        <CatchField recipe="input" title="Ramp starts on" keyboardType="date" value={rampStartsOn} onChanged={setRampStartsOn} />
        <CatchField recipe="input" title="Starting limit per day" keyboardType="number" value={starting} onChanged={setStarting} />
        <CatchField recipe="input" title="Added each week" keyboardType="number" value={weekly} onChanged={setWeekly} />
        <CatchField recipe="input" title="Most per day" keyboardType="number" value={maximum} onChanged={setMaximum} />
        <CatchField recipe="input" title="Days before a follow-up" keyboardType="number" value={followUp} onChanged={setFollowUp} />
        {problem ? <CatchText as="p" variant="body-small" tone="secondary" role="alert">{problem}</CatchText> : null}
      </CatchStack>
    </CatchSheet>
  );
}

function QualificationPolicySheet({controller, onClose}: {controller: SalesOutreachController; onClose: () => void}) {
  const current = controller.status.data?.qualification;
  const [text, setText] = useState("");
  const [problem, setProblem] = useState("");
  const save = async () => {
    let policy: unknown;
    try {
      policy = JSON.parse(text);
    } catch {
      setProblem("This isn't valid JSON."); return;
    }
    if (!policy || typeof policy !== "object" || Array.isArray(policy)) {
      setProblem("Paste one policy object with policyId, version and rules."); return;
    }
    setProblem("");
    if (await controller.saveQualificationPolicy(policy as Record<string, unknown>)) onClose();
  };
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title="Qualification policy" subtitle="Settings · Sales · Owner"
      footer={<CatchButton fullWidth label="Save policy" onPressed={controller.isSaving ? null : () => void save()} />}>
      <CatchStack gap={16}>
        <CatchText as="p" variant="body-small" tone="secondary">
          {current ? `Active: ${current.policyId ?? "unnamed"} ${current.version ?? ""} · ${current.rules} rules · ${current.holds} holds.` :
            "No policy is set yet, so no host qualifies for outreach."} Saving replaces the whole policy; changed rules need a new version.
        </CatchText>
        <CatchField recipe="input" title="Policy JSON" maxLines={14} value={text} onChanged={setText}
          inputHint='{"policyId": "…", "version": "…", "rules": […], "holds": […]}' />
        {problem ? <CatchText as="p" variant="body-small" tone="secondary" role="alert">{problem}</CatchText> : null}
      </CatchStack>
    </CatchSheet>
  );
}

function TemplatesSheet({controller, onClose}: {controller: SalesOutreachController; onClose: () => void}) {
  const current = controller.status.data?.templates;
  const [text, setText] = useState(() => JSON.stringify(current?.items ?? [], null, 2));
  const [problem, setProblem] = useState("");
  const save = async () => {
    let templates: unknown;
    try {
      templates = JSON.parse(text);
    } catch {
      setProblem("This isn't valid JSON."); return;
    }
    if (!Array.isArray(templates)) {
      setProblem("Paste a list of templates, each with templateId, kind, text and offer."); return;
    }
    setProblem("");
    if (await controller.saveTemplates(templates as SalesOutreachTemplate[])) onClose();
  };
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title="Message templates" subtitle="Settings · Sales · Owner"
      footer={<CatchButton fullWidth label="Save templates" onPressed={controller.isSaving ? null : () => void save()} />}>
      <CatchStack gap={16}>
        <CatchText as="p" variant="body-small" tone="secondary">
          A clause that repeats a template word for word is approved by it. Editing or removing a template stops its clauses
          from counting as approved. Mark the line that names the founding offer with "offer": "founding_place"; it is used
          only while the host's city has places left. Write {"{city}"} where the host's own city belongs.
        </CatchText>
        <CatchField recipe="input" title="Templates JSON" maxLines={14} value={text} onChanged={setText}
          inputHint='[{"templateId": "…", "kind": "capability", "text": "…", "offer": null}]' />
        {problem ? <CatchText as="p" variant="body-small" tone="secondary" role="alert">{problem}</CatchText> : null}
      </CatchStack>
    </CatchSheet>
  );
}

/** Why nothing is in hand, and what would put something there. */
function nothingInHand(status: SalesOutreachStatus): string {
  if (!status.policy) return "Set the daily limit in Settings → Sales first.";
  if (status.sendable) return "Take the next messages, send each exactly as written, then mark it.";
  if (status.waiting) return "Approved messages are waiting, but none can go out now.";
  return status.drafts?.pending ? "Approve a message first. Approved messages come out here." :
    "No message is approved and waiting to go out.";
}

/** Sales → Messages → To send: the approved messages this person sends by hand, and the ones nobody reported. */
export function SalesOutreachWorkspace({controller}: {controller: SalesOutreachController}) {
  const {status, items, held} = controller;
  return (
    <>
      <CatchSection title="In hand" {...(status.data ? {count: items.length} : {})} dividers="none"
        action={{label: "Send the next messages", onPressed: () => { if (!controller.isSaving) void controller.takeNext(); }}}>
        {status.isError ? <CatchEmptyState title="Outreach status could not be loaded"
          actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={() => void status.refetch()} />} /> : null}
        {status.isPending ? <CatchText as="p" variant="body-small" tone="secondary">Loading outreach…</CatchText> : null}
        {status.data ? <CatchText as="p" variant="body-small" tone="secondary" role="status">{outreachStatusLine(status.data)}</CatchText> : null}
        {held ? <CatchText as="p" variant="body-small" tone="secondary">{held}</CatchText> : null}
        {status.data && !items.length ? <CatchEmptyState title="No messages in hand" message={nothingInHand(status.data)} /> : null}
      </CatchSection>
      {(status.data?.unconfirmed?.items ?? []).map((item) =>
        <UnconfirmedOutreachRow key={item.draftId} controller={controller} item={item} />)}
      {items.map((item) => <OutreachItemRow key={item.draftId} controller={controller} item={item} />)}
    </>
  );
}

/** Settings → Sales: the Owner's daily limits, qualification policy and message templates. */
export function SalesOutreachPolicyWorkspace({controller}: {controller: SalesOutreachController}) {
  const [sheet, setSheet] = useState<"limits" | "qualification" | "templates" | null>(null);
  const {status} = controller;
  const {policy, qualification, templates} = status.data ?? {};
  return (
    <>
      <CatchSection title="Outreach rules" container="tile">
        {status.isError ? <CatchEmptyState title="Outreach rules could not be loaded"
          actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={() => void status.refetch()} />} /> : null}
        {status.isPending ? <CatchText as="p" variant="body-small" tone="secondary">Loading outreach rules…</CatchText> : null}
        {status.data ? <CatchStack gap={12}>
          <CatchIndexRow title="Daily outreach limits" titleVariant="body-small"
            subtitle={policy ? `${policy.startingDailyCap} a day, +${policy.weeklyIncrease} a week, up to ${policy.maximumDailyCap}` : "Not set"}
            onTap={() => setSheet("limits")} />
          <CatchIndexRow title="Qualification policy" titleVariant="body-small"
            subtitle={qualification ? `${qualification.policyId ?? "unnamed"} ${qualification.version ?? ""}` : "Not set"}
            onTap={() => setSheet("qualification")} />
          <CatchIndexRow title="Message templates" titleVariant="body-small"
            subtitle={templates ? `${templates.items.length} templates` : "Not set"}
            onTap={() => setSheet("templates")} />
        </CatchStack> : null}
      </CatchSection>
      {sheet === "limits" ? <OutreachPolicySheet controller={controller} onClose={() => setSheet(null)} /> : null}
      {sheet === "qualification" ? <QualificationPolicySheet controller={controller} onClose={() => setSheet(null)} /> : null}
      {sheet === "templates" ? <TemplatesSheet controller={controller} onClose={() => setSheet(null)} /> : null}
    </>
  );
}
