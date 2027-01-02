import {monthDay, readerTimeZone} from "@catch/web-data/dates";
import {brand} from "@catch/brand";
import {
  CatchButton,
  CatchEmptyState,
  CatchField,
  CatchForm,
  CatchIndexRow,
  CatchMomentField,
  CatchNotice,
  CatchPaneLayout,
  CatchSection,
  CatchSkeleton,
  CatchStack,
  CatchText,
  CatchViewport,
  CatchWorkspaceHeader,
} from "@catch/web-ui";
import {useCallback, useState} from "react";
import {errorText} from "../../../shared/errors/errorText";
import {selectOptions} from "../../../shared/ui/selectOptions";
import {submitForm} from "../../../shared/ui/submitForm";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import {usePartnerWorkspaceController} from "../controllers/usePartnerWorkspaceController";
import {PartnerDemoReviewWorkspace} from "./PartnerDemoReviewWorkspace";
import {PartnerOutreachWorkspace} from "./PartnerOutreachWorkspace";
import {PartnerWordingWorkspace} from "./PartnerWordingWorkspace";
import type {PartnerLead, PartnerWorkspace} from "../api/partnerRepository";

const submissionLabels: Record<PartnerWorkspace["submissions"][number]["status"], string> = {
  needs_identity_review: "We are checking it", linked: "We know them now", dismissed: "Not taken on",
};
const claimLabels: Record<PartnerLead["organizer"]["claimState"], string> = {
  unclaimed: "Nobody runs their page yet", claimPending: "They asked to run their page", claimed: "They run their page",
  verified: "They run their page", suppressed: "Their page is hidden",
};

export function PartnerWorkspaceScreen({actorUid, isCurrentSession, onSignOut}: {actorUid: string;
  isCurrentSession: () => boolean; onSignOut: () => void}) {
  const c = usePartnerWorkspaceController({actorUid, isCurrentSession});
  const [recoveries, setRecoveries] = useState<Record<string, boolean>>({});
  const reportRecovery = useCallback((scope: string, unresolved: boolean) => {
    setRecoveries((old) => old[scope] === unresolved ? old : {...old, [scope]: unresolved});
  }, []);
  const operationPending = useAdminOperationPending();
  const unresolvedOutreach = Object.values(recoveries).some(Boolean);
  const pending = operationPending || unresolvedOutreach;
  const [displayName, setDisplayName] = useState("");
  const [name, setName] = useState(""); const [city, setCity] = useState("");
  const [url, setUrl] = useState(""); const [relationship, setRelationship] = useState("");
  const data = c.data;
  const retained = c.workspace.data?.membership.uid === actorUid && isCurrentSession() ? c.workspace.data : undefined;
  const membershipRequired = !data && c.workspace.error &&
    "code" in c.workspace.error && c.workspace.error.code === "functions/permission-denied";
  return <CatchViewport register="quiet"><CatchPaneLayout pattern="reading" main={<>
    <CatchWorkspaceHeader title={`${brand.name} referral partners`} actions={<>
      <CatchButton
        label="Load the latest"
        onPressed={operationPending || c.workspace.isFetching ? null : () => void c.workspace.refetch()}
        size="sm"
        variant="secondary"
      />
      <CatchButton label="Sign out" onPressed={operationPending ? null : onSignOut} size="sm" variant="quiet" />
    </>} />
    <CatchStack gap={28}>
    <CatchText as="p" tone="secondary" variant="body-small">Introduce organizers you know, and help us talk to them.</CatchText>
    {unresolvedOutreach && <CatchText tone="secondary" as="p" variant="body-small">We couldn't confirm your last change. Load the latest to see whether it worked. If you sign out, you can't send it again.</CatchText>}
    {c.error && <CatchNotice body={c.error} recipe="inline" tone="danger" />}
    {c.needsRetry && <CatchStack direction="row"><CatchButton label="Send it again" onPressed={pending || c.workspace.isFetching ? null : () => void c.retry()} variant="secondary" /></CatchStack>}
    {c.notice && <CatchNotice body={c.notice} recipe="inline" tone="success" />}
    {c.workspace.isLoading && <CatchSkeleton label="Loading your page" shape="rows" />}
    {membershipRequired ? <CatchSection dividers="none" title="Become a referral partner"><CatchStack gap={12}>
      <CatchText tone="secondary" as="p" variant="body-small">You can suggest organizers and help with the ones we give you. You don't work for {brand.name}, and you can't change an organizer's page. We decide separately which words you may use in public.</CatchText>
      <CatchForm onSubmit={(e) => {e.preventDefault(); void c.save("register", {
        displayName: displayName.trim(), termsVersion: "referral-preview-v1"});}}><CatchStack gap={12}>
        <CatchField
          recipe="input"
          title="Your name"
          value={displayName}
          onChanged={setDisplayName}
          inputMode={pending ? "inactive" : "editable"}
        />
        <CatchStack direction="row"><CatchButton label="Become a partner" onPressed={pending || !displayName.trim() ? null : submitForm} type="submit" /></CatchStack>
      </CatchStack></CatchForm>
    </CatchStack></CatchSection> : c.workspace.error ? <CatchNotice body={errorText(c.workspace.error, "Your page could not be loaded. Load it again.")} recipe="inline" tone="danger" /> : null}
    {data && <>
      <CatchSection dividers="none" title="Suggest an organizer"><CatchStack gap={12}>
        <CatchText tone="secondary" as="p" variant="body-small">We check who they are first. Nothing is published until we do.</CatchText>
        <CatchForm onSubmit={(e) => {e.preventDefault(); void c.save("nominate", {
          name: name.trim(), city: city.trim(), url: url.trim(), relationshipContext: relationship.trim() || null})
          .then((saved) => {if (saved) {setName(""); setCity(""); setUrl(""); setRelationship("");}});}}><CatchStack gap={12}>
          <CatchField
            recipe="input"
            title="Organizer name"
            value={name}
            onChanged={setName}
            inputMode={pending ? "inactive" : "editable"}
          />
          <CatchField
            recipe="input"
            title="City or region"
            value={city}
            onChanged={setCity}
            inputMode={pending ? "inactive" : "editable"}
          />
          <CatchField
            recipe="input"
            title="Official site or event link"
            value={url}
            onChanged={setUrl}
            inputMode={pending ? "inactive" : "editable"}
          />
          <CatchField
            recipe="input"
            maxLines={3}
            title="How you know them (optional)"
            value={relationship}
            onChanged={setRelationship}
            inputMode={pending ? "inactive" : "editable"}
          />
          <CatchStack direction="row"><CatchButton label="Send" onPressed={pending || !name.trim() || !city.trim() || !url.trim() ? null : submitForm} type="submit" /></CatchStack>
        </CatchStack></CatchForm>
      </CatchStack></CatchSection>
      <CatchSection title="Organizers you suggested">
        {data.submissions.length ? data.submissions.map((s) => <CatchIndexRow key={s.intentId} title={s.name} value={submissionLabels[s.status]} />) :
          <CatchEmptyState title="None yet. Start with one organizer you can introduce." variant="inline" />}
      </CatchSection>
    </>}
    {/* Stays open while access is checked again each minute, and goes the moment that check is refused. */}
    {retained && !c.workspace.isError && <PartnerWordingWorkspace actorUid={actorUid} grants={retained.permissions ?? []}
      leads={retained.leads} isCurrentSession={isCurrentSession} />}
    {retained && <CatchSection dividers="none" title="Organizers we gave you"><CatchStack gap={28}>
        {retained.leads.length ? retained.leads.map((lead) => renderLead(lead, pending, c.save, actorUid, isCurrentSession, retained.membership.expiresAt, !!data, reportRecovery)) :
          <CatchEmptyState title={"None now. When we have one for you, it shows here."} variant="inline" />}
        {data?.nextCursor || c.cursor ? <CatchStack direction="row" gap={8} wrap>
          {data?.nextCursor && <CatchButton label="More" onPressed={pending ? null : () => c.setCursor(data.nextCursor)} size="sm" variant="secondary" />}
          {c.cursor && <CatchButton label="First page" onPressed={pending ? null : () => c.setCursor(null)} size="sm" variant="secondary" />}
        </CatchStack> : null}
      </CatchStack></CatchSection>}
    </CatchStack>
  </>} /></CatchViewport>;
}
function renderLead(lead: PartnerLead, pending: boolean,
  save: ReturnType<typeof usePartnerWorkspaceController>["save"], actorUid: string,
  isCurrentSession: () => boolean, membershipExpiresAt: string, visible: boolean, onRecoveryChange: (scope: string, unresolved: boolean) => void) {
  return <LeadReview key={`${lead.assignment.organizerId}:${lead.assignment.revision}`} lead={lead} pending={pending} save={save} actorUid={actorUid}
    isCurrentSession={isCurrentSession} membershipExpiresAt={membershipExpiresAt} visible={visible} onRecoveryChange={onRecoveryChange} />;
}
function LeadReview({lead, pending, save, actorUid, isCurrentSession, membershipExpiresAt, visible, onRecoveryChange}: {lead: PartnerLead; pending: boolean;
  save: ReturnType<typeof usePartnerWorkspaceController>["save"]; actorUid: string;
  isCurrentSession: () => boolean; membershipExpiresAt: string; visible: boolean; onRecoveryChange: (scope: string, unresolved: boolean) => void}) {
  const [relationship, setRelationship] = useState(lead.assignment.relationshipContext ?? "");
  const [channel, setChannel] = useState(lead.assignment.channel ?? "whatsapp");
  const [nextAction, setNextAction] = useState(lead.assignment.nextAction);
  const [reviewAt, setReviewAt] = useState<string | null>(lead.assignment.reviewAt);
  return <>
    {visible && <CatchSection dividers="none" title={lead.organizer.name}><CatchStack gap={12}>
    <CatchText tone="secondary" as="p" variant="body-small">{[lead.organizer.city, lead.assignment.status === "offered" ? "Waiting for your answer" : "You took it on",
      claimLabels[lead.organizer.claimState]].filter(Boolean).join(" · ")}</CatchText>
    <CatchText tone="secondary" as="p" variant="body-small">Next step: {lead.assignment.nextAction}. Due by {monthDay(lead.assignment.reviewAt, readerTimeZone)}.</CatchText>
    {lead.assignment.status === "offered" && <CatchForm onSubmit={(e) => {e.preventDefault(); void save("decide", {
      organizerId: lead.organizer.organizerId, expectedRevision: lead.assignment.revision,
      decision: "accept", channel, relationshipContext: relationship.trim() || null});}}><CatchStack gap={12}>
      <CatchField
        recipe="input"
        maxLines={3}
        title="How you know them"
        value={relationship}
        onChanged={setRelationship}
        inputMode={pending ? "inactive" : "editable"}
      />
      <CatchField
        recipe="select"
        title="How you normally talk"
        value={channel}
        onChanged={(value) => setChannel(value ?? "")}
        inputMode={pending ? "inactive" : "editable"}
        {...selectOptions([{value: "whatsapp", label: "WhatsApp"}, {value: "email", label: "Email"}, {value: "other", label: "Other"}])}
      />
      <CatchStack direction="row" gap={8} wrap>
        <CatchButton label="Take it on" onPressed={pending ? null : submitForm} type="submit" variant="secondary" />
        <CatchButton label="Decline" onPressed={pending ? null : () => void save("decide", {
        organizerId: lead.organizer.organizerId, expectedRevision: lead.assignment.revision,
        decision: "decline", channel: null, relationshipContext: relationship.trim() || null})} variant="secondary" />
      </CatchStack>
    </CatchStack></CatchForm>}
    {lead.assignment.status === "accepted" && <CatchForm onSubmit={(e) => {
      e.preventDefault(); if (!reviewAt) return;
      void save("update", {organizerId: lead.organizer.organizerId,
        expectedRevision: lead.assignment.revision, relationshipContext: relationship.trim() || null,
        channel, nextAction: nextAction.trim(), reviewAt});
    }}><CatchStack gap={12}>
      <CatchField
        recipe="input"
        maxLines={3}
        title="How you know them"
        value={relationship}
        onChanged={setRelationship}
        inputMode={pending ? "inactive" : "editable"}
      />
      <CatchField
        recipe="select"
        title="How you normally talk"
        value={channel}
        onChanged={(value) => setChannel(value ?? "")}
        inputMode={pending ? "inactive" : "editable"}
        {...selectOptions([{value: "whatsapp", label: "WhatsApp"}, {value: "email", label: "Email"}, {value: "other", label: "Other"}])}
      />
      <CatchField
        recipe="input"
        title="Your next step"
        value={nextAction}
        onChanged={setNextAction}
        inputMode={pending ? "inactive" : "editable"}
      />
      <CatchMomentField label="Look at it again on" value={reviewAt} onChanged={pending ? null : setReviewAt} />
      <CatchStack direction="row"><CatchButton label="Save" onPressed={pending || !nextAction.trim() || !reviewAt ? null : submitForm} type="submit" variant="secondary" /></CatchStack>
      <CatchText tone="secondary" as="p" variant="body-small">Saving this sends nothing to the organizer.</CatchText>
    </CatchStack></CatchForm>}
    </CatchStack></CatchSection>}
    {lead.assignment.status === "accepted" && <PartnerOutreachWorkspace actorUid={actorUid}
      organizerId={lead.organizer.organizerId} assignmentRevision={lead.assignment.revision}
      accessExpiresAt={new Date(Math.min(Date.parse(membershipExpiresAt), Date.parse(lead.assignment.expiresAt))).toISOString()}
      isCurrentSession={isCurrentSession} channel={lead.assignment.channel} parentAccessCurrent={visible} onRecoveryChange={onRecoveryChange} />}
    {lead.assignment.status === "accepted" && <PartnerDemoReviewWorkspace actorUid={actorUid}
      organizerId={lead.organizer.organizerId} assignmentRevision={lead.assignment.revision}
      accessExpiresAt={new Date(Math.min(Date.parse(membershipExpiresAt), Date.parse(lead.assignment.expiresAt))).toISOString()}
      isCurrentSession={isCurrentSession} parentAccessCurrent={visible} onRecoveryChange={onRecoveryChange} />}
  </>;
}
