import {CatchButton, CatchCheckboxInput, CatchEmptyState, CatchField, CatchIndexRow, CatchSheet, CatchStack, CatchText} from "@catch/web-ui";
import {useEffect, useId, useState} from "react";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import {campaignName, partnerWordingChannelLabel, partnerWordingChannels, type PartnerWordingChannel} from
  "../../../shared/domain/partnerWording";
import {selectOptions} from "../../../shared/ui/selectOptions";
import type {PartnerAccess, PartnerWordingPermission} from "../api/salesPartnerAccess";
import type {SalesPartnerWordingApi} from "../api/salesPartnerWording";
import {useSalesPartnerWordingController} from "../controllers/useSalesPartnerWordingController";

const day = (value: string) => new Date(value).toLocaleDateString("en-IN", {day: "numeric", month: "short"});
const MONTH = 30 * 86_400_000;
/** A date-and-time field's value in the reader's own time zone. */
const localTime = (at: number) => new Date(at - new Date(at).getTimezoneOffset() * 60_000).toISOString().slice(0, 16);

/**
 * The approved wording the host's partner may use, under their row: each permission with a way to end it,
 * and one button to allow more. It never sends or publishes anything.
 */
export function SalesPartnerWordingWorkspace({actorUid, access, partnerName, organizerName, api}: {
  actorUid: string; access: PartnerAccess; partnerName: string; organizerName: string; api?: SalesPartnerWordingApi;
}) {
  const [sheet, setSheet] = useState<"allow" | PartnerWordingPermission | null>(null);
  const wording = useSalesPartnerWordingController(actorUid, access.organizerId, access, sheet === "allow", api);
  const working = access.assignment?.state === "accepted" && access.membership?.state === "active";
  const permissions = (access.permissions ?? []).filter((permission) => permission.state === "active");
  if (!working && !permissions.length) return null;
  const close = () => {wording.clearPreview(); wording.clearError(); setSheet(null);};
  return (
    <>
      <CatchIndexRow title="Wording they can use" titleVariant="body-small"
        subtitle={permissions.length ? `${permissions.length} allowed` : `${partnerName} has no approved wording about this host`}
        {...(working ? {trailing: <CatchButton label="Allow wording" variant="secondary" size="sm"
          onPressed={() => setSheet("allow")} />} : {})} />
      {permissions.map((permission) => (
        <CatchIndexRow key={permission.grantId} title={campaignName(permission.campaignId)} titleVariant="body-small"
          subtitle={`${partnerWordingChannelLabel(permission.channel)}, until ${day(permission.expiresAt)}`}
          trailing={<CatchButton label="End" semanticsLabel={`End ${campaignName(permission.campaignId)}`}
            variant="secondary" size="sm" onPressed={() => setSheet(permission)} />} />
      ))}
      {sheet === "allow" ? <AllowSheet wording={wording} partnerName={partnerName} organizerName={organizerName} onClose={close} /> : null}
      {sheet && sheet !== "allow" ? <EndSheet wording={wording} permission={sheet} partnerName={partnerName} onClose={close} /> : null}
    </>
  );
}

type Wording = ReturnType<typeof useSalesPartnerWordingController>;

function AllowSheet({wording: c, partnerName, organizerName, onClose}: {
  wording: Wording; partnerName: string; organizerName: string; onClose: () => void;
}) {
  const operationPending = useAdminOperationPending();
  const [chosen, setChosen] = useState<string[]>([]);
  const [campaign, setCampaign] = useState("");
  const [channel, setChannel] = useState<PartnerWordingChannel>("email");
  const [until, setUntil] = useState("");
  const [reason, setReason] = useState("");
  const checkedId = useId();
  // The checked words appear below the fields, so bring them into view.
  useEffect(() => {
    if (c.preview) document.getElementById(checkedId)?.scrollIntoView?.({block: "start"});
  }, [c.preview, checkedId]);
  const locked = operationPending || c.unconfirmed;
  const latest = c.preview ? Math.min(Date.parse(c.preview.expiresBefore), Date.now() + MONTH - 3_600_000) : 0;
  const ends = until || (latest ? localTime(latest) : "");
  const endsAt = Date.parse(ends);
  const ready = !locked && reason.trim() && endsAt > Date.now() && endsAt <= latest;
  const change = <T,>(setter: (value: T) => void) => (value: T) => {setter(value); c.clearPreview();};
  const allow = async () => {
    if (await c.approve(new Date(endsAt).toISOString(), reason)) onClose();
  };
  const footer = c.unconfirmed ?
    <CatchButton label="Retry the same request" variant="secondary" onPressed={operationPending ? null : () => void c.retry().then((done) => {if (done) onClose();})} /> :
    c.preview ? <CatchButton label={c.busy ? "Allowing" : `Allow ${partnerName}`} onPressed={ready ? () => void allow() : null} /> :
      <CatchButton label={c.busy ? "Checking" : "Check the wording"}
        onPressed={locked || !chosen.length || !campaign.trim() ? null : () => void c.check(campaign, channel, chosen)} />;
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title={`Allow ${partnerName} to use wording`} subtitle={organizerName} footer={footer}>
      <CatchStack gap={28}>
        <CatchText tone="secondary" as="p" variant="body-small">
          {partnerName} can copy these exact words for one campaign. Nothing is sent or published for them.
        </CatchText>
        {c.choicesError ? <CatchStack gap={12}>
          <CatchText as="p" tone="danger" variant="body-small" role="alert">{c.choicesError}</CatchText>
          <CatchStack direction="row"><CatchButton label="Try again" size="sm" variant="secondary" onPressed={c.reloadChoices} /></CatchStack>
        </CatchStack> : !c.choices ? <CatchText as="p" tone="secondary" variant="body-small">Loading approved wording</CatchText> :
          !c.choices.length ? <CatchEmptyState variant="inline"
            title="No approved wording to share. Approve some under Drafting first." /> :
            <CatchStack gap={12}>
              {c.choices.map((clause) => <CatchCheckboxInput key={clause.clauseId} label={clause.text} value={chosen.includes(clause.clauseId)}
                onChanged={locked || (chosen.length >= 12 && !chosen.includes(clause.clauseId)) ? null :
                  (on) => change(setChosen)(on ? [...chosen, clause.clauseId] : chosen.filter((id) => id !== clause.clauseId))} />)}
            </CatchStack>}
        <CatchStack gap={12}>
          <CatchField recipe="input" title="Campaign" value={campaign} maxLength={60} onChanged={change(setCampaign)}
            inputMode={locked ? "inactive" : "editable"} helperText="A name you both recognize. Using it again replaces what they had." />
          <CatchField recipe="select" title="Where they'll use it" value={channel} inputMode={locked ? "inactive" : "editable"}
            onChanged={(value) => change(setChannel)((value ?? "email") as PartnerWordingChannel)} {...selectOptions(partnerWordingChannels)} />
        </CatchStack>
        {c.preview ? <CatchStack gap={12} id={checkedId}>
          <CatchText as="h3" variant="title-row">What {partnerName} will see</CatchText>
          {c.preview.assets.map((asset) => <CatchText key={asset.assetId} as="p" variant="body-small">{asset.text}</CatchText>)}
          <CatchField recipe="input" title="They can use it until" keyboardType="datetime" value={ends} onChanged={setUntil}
            inputMode={locked ? "inactive" : "editable"} helperText={`No later than ${day(new Date(latest).toISOString())}.`} />
          <CatchField recipe="input" title="Why" maxLines={2} maxLength={1000} value={reason} onChanged={setReason}
            inputMode={locked ? "inactive" : "editable"} helperText="The partner isn't shown this." />
        </CatchStack> : null}
        {c.error ? <CatchText as="p" tone="danger" variant="body-meta" role="alert">{c.error}</CatchText> : null}
      </CatchStack>
    </CatchSheet>
  );
}

function EndSheet({wording: c, permission, partnerName, onClose}: {
  wording: Wording; permission: PartnerWordingPermission; partnerName: string; onClose: () => void;
}) {
  const operationPending = useAdminOperationPending();
  const [reason, setReason] = useState("");
  const locked = operationPending || c.unconfirmed;
  const end = async () => {if (await (c.unconfirmed ? c.retry() : c.end(permission, reason))) onClose();};
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title={`End ${campaignName(permission.campaignId)}`} subtitle={partnerName}
      footer={c.unconfirmed ? <CatchButton label="Retry the same request" variant="secondary" onPressed={operationPending ? null : () => void end()} /> :
        <CatchButton label={c.busy ? "Ending" : "End permission"} variant="danger" onPressed={locked || !reason.trim() ? null : () => void end()} />}>
      <CatchStack gap={12}>
        <CatchText tone="secondary" as="p" variant="body-small">
          {partnerName} stops seeing this wording. What they already sent stays sent.
        </CatchText>
        <CatchField recipe="input" title="Why" maxLines={3} maxLength={1000} value={reason} onChanged={setReason}
          inputMode={locked ? "inactive" : "editable"} helperText="The partner isn't shown this." />
        {c.error ? <CatchText as="p" tone="danger" variant="body-meta" role="alert">{c.error}</CatchText> : null}
      </CatchStack>
    </CatchSheet>
  );
}
