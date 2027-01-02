import {monthDay, readerTimeZone} from "@catch/web-data/dates";
import {CatchButton, CatchIndexRow, CatchSection, CatchStack, CatchText} from "@catch/web-ui";
import {useState} from "react";
import {campaignName, partnerWordingChannelLabel} from "../../../shared/domain/partnerWording";
import type {PartnerLead, PartnerWordingGrant} from "../api/partnerRepository";
import {usePartnerWordingController} from "../controllers/usePartnerWordingController";

/** The approved wording this partner may use, by campaign. They open one to read and copy its exact words. */
export function PartnerWordingWorkspace({actorUid, grants, leads, isCurrentSession}: {
  actorUid: string; grants: PartnerWordingGrant[]; leads: PartnerLead[]; isCurrentSession: () => boolean;
}) {
  if (!grants.length) return null;
  return <CatchSection title="Wording you can use">
    {grants.map((grant) => <PartnerWordingRow key={`${grant.grantId}:${grant.revision}`} actorUid={actorUid} grant={grant}
      organizerName={leads.find((lead) => lead.organizer.organizerId === grant.organizerId)?.organizer.name ?? null}
      isCurrentSession={isCurrentSession} />)}
  </CatchSection>;
}

function PartnerWordingRow({actorUid, grant, organizerName, isCurrentSession}: {
  actorUid: string; grant: PartnerWordingGrant; organizerName: string | null; isCurrentSession: () => boolean;
}) {
  const [open, setOpen] = useState(false);
  const [copied, setCopied] = useState<string | null>(null);
  const c = usePartnerWordingController({actorUid, grant, open, isCurrentSession});
  const until = monthDay(grant.expiresAt, readerTimeZone);
  const copy = async (assetId: string, text: string) => {
    try {
      await navigator.clipboard.writeText(text); setCopied(assetId);
    } catch {
      setCopied("failed");
    }
  };
  return <CatchStack gap={12}>
    <CatchIndexRow title={campaignName(grant.campaignId)}
      subtitle={[organizerName, partnerWordingChannelLabel(grant.channel), `until ${until}`].filter(Boolean).join(" · ")}
      trailing={<CatchButton label={open ? "Close" : "Read"} size="sm" variant="secondary"
        onPressed={() => {setOpen(!open); setCopied(null);}} />} />
    {c.error ? <CatchStack gap={12}>
      <CatchText as="p" tone="danger" variant="body-small" role="alert">{c.error}</CatchText>
      <CatchStack direction="row"><CatchButton label="Try again" size="sm" variant="secondary" onPressed={c.refresh} /></CatchStack>
    </CatchStack> : c.ended ? <CatchText as="p" tone="secondary" variant="body-small">This permission has ended. Don't use its wording.</CatchText> :
      open && !c.assets ? <CatchText as="p" tone="secondary" variant="body-small">Loading the wording</CatchText> : null}
    {c.assets?.map((asset) => <CatchStack key={asset.assetId} gap={8}>
      <CatchText as="p" variant="body-small">{asset.text}</CatchText>
      <CatchStack direction="row"><CatchButton label={copied === asset.assetId ? "Copied" : "Copy"} size="sm" variant="secondary"
        onPressed={() => void copy(asset.assetId, asset.text)} /></CatchStack>
    </CatchStack>)}
    {copied === "failed" ? <CatchText as="p" tone="danger" variant="body-small" role="alert">Copying didn't work. Select the words and copy them.</CatchText> : null}
    {c.assets ? <CatchText as="p" tone="secondary" variant="body-small">Use these words as they are, for this campaign only.</CatchText> : null}
  </CatchStack>;
}
