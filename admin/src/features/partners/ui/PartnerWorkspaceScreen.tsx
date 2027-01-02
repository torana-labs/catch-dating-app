import {monthDay, readerTimeZone} from "@catch/web-data/dates";
import {brand} from "@catch/brand";
import {
  CatchButton, CatchEmptyState, CatchField, CatchForm, CatchIndexRow, CatchNotice, CatchPaneLayout,
  CatchSection, CatchSkeleton, CatchStack, CatchText, CatchViewport, CatchWorkspaceHeader,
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
import type {PartnerLead} from "../api/partnerRepository";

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
        label="Refresh partner access"
        onPressed={operationPending || c.workspace.isFetching ? null : () => void c.workspace.refetch()}
        size="sm"
        variant="secondary"
      />
      <CatchButton label="Sign out" onPressed={operationPending ? null : onSignOut} size="sm" variant="quiet" />
    </>} />
    <CatchStack gap={28}>
    <CatchText as="p" tone="secondary" variant="body-small">Introduce an organizer, review the preparation, and keep the next action clear.</CatchText>
    {unresolvedOutreach && <CatchText tone="secondary" as="p" variant="body-small">A preparation action is unconfirmed. Refresh access to reconcile it, or sign out to leave this session. Signing out discards local retry details.</CatchText>}
    {c.error && <CatchNotice body={c.error} recipe="inline" tone="danger" />}
    {c.needsRetry && <CatchStack direction="row"><CatchButton label="Retry interrupted save" onPressed={pending || c.workspace.isFetching ? null : () => void c.retry()} size="sm" variant="secondary" /></CatchStack>}
    {c.notice && <CatchNotice body={c.notice} recipe="inline" tone="success" />}
    {c.workspace.isLoading && <CatchSkeleton label="Checking your workspace" shape="rows" />}
    {membershipRequired ? <CatchSection dividers="none" title="Accept a bounded referral role"><CatchStack gap={12}>
      <CatchText tone="secondary" as="p" variant="body-small">You can nominate organizers and review leads assigned to you. You are a prospective collaborator.
        This role does not make you a {brand.name} employee or grant organizer control. Marketing access is granted separately.</CatchText>
      <CatchForm onSubmit={(e) => {e.preventDefault(); void c.save("register", {
        displayName: displayName.trim(), termsVersion: "referral-preview-v1"});}}><CatchStack gap={12}>
        <CatchField
          recipe="input"
          title="Your name"
          value={displayName}
          onChanged={setDisplayName}
          inputMode={pending ? "inactive" : "editable"}
        />
        <CatchStack direction="row"><CatchButton label="Accept referral role" onPressed={pending || !displayName.trim() ? null : submitForm} type="submit" size="sm" /></CatchStack>
      </CatchStack></CatchForm>
    </CatchStack></CatchSection> : c.workspace.error ? <CatchNotice body={errorText(c.workspace.error, "Your workspace could not be loaded. Refresh partner access to try again.")} recipe="inline" tone="danger" /> : null}
    {data && <>
      <CatchSection dividers="none" title="Nominate an organizer"><CatchStack gap={12}>
        <CatchText tone="secondary" as="p" variant="body-small">A nomination is self-reported and requires identity review. It creates no claim or published listing.</CatchText>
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
          <CatchStack direction="row"><CatchButton label="Submit for review" onPressed={pending || !name.trim() || !city.trim() || !url.trim() ? null : submitForm} type="submit" size="sm" /></CatchStack>
        </CatchStack></CatchForm>
      </CatchStack></CatchSection>
      <CatchSection title="Your nominations">
        {data.submissions.length ? data.submissions.map((s) => <CatchIndexRow key={s.intentId} title={s.name} value={s.status.replaceAll("_", " ")} />) :
          <CatchEmptyState title="No nominations yet. Start with one organizer you can introduce." variant="inline" />}
      </CatchSection>
    </>}
    {/* Stays open while access is checked again each minute, and goes the moment that check is refused. */}
    {retained && !c.workspace.isError && <PartnerWordingWorkspace actorUid={actorUid} grants={retained.permissions ?? []}
      leads={retained.leads} isCurrentSession={isCurrentSession} />}
    {retained && <CatchSection dividers="none" title="Assigned leads"><CatchStack gap={28}>
        {retained.leads.length ? retained.leads.map((lead) => renderLead(lead, pending, c.save, actorUid, isCurrentSession, retained.membership.expiresAt, !!data, reportRecovery)) :
          <CatchEmptyState title={`No current assignments. A ${brand.name} lead owner will review identity and offer eligible leads here.`} variant="inline" />}
        {data?.nextCursor || c.cursor ? <CatchStack direction="row" gap={8} wrap>
          {data?.nextCursor && <CatchButton label="More leads" onPressed={pending ? null : () => c.setCursor(data.nextCursor)} size="sm" variant="secondary" />}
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
  const [reviewAt, setReviewAt] = useState(lead.assignment.reviewAt.slice(0, 16));
  return <>
    {visible && <CatchSection dividers="none" title={lead.organizer.name}><CatchStack gap={12}>
    <CatchText tone="secondary" as="p" variant="body-small">{lead.organizer.city} · {lead.assignment.status} · claim: {lead.organizer.claimState}</CatchText>
    <CatchText tone="secondary" as="p" variant="body-small">Next action: {lead.assignment.nextAction}. Review by {monthDay(lead.assignment.reviewAt, readerTimeZone)}.</CatchText>
    {lead.assignment.status === "offered" && <CatchForm onSubmit={(e) => {e.preventDefault(); void save("decide", {
      organizerId: lead.organizer.organizerId, expectedRevision: lead.assignment.revision,
      decision: "accept", channel, relationshipContext: relationship.trim() || null});}}><CatchStack gap={12}>
      <CatchField
        recipe="input"
        maxLines={3}
        title="Relationship context"
        value={relationship}
        onChanged={setRelationship}
        inputMode={pending ? "inactive" : "editable"}
      />
      <CatchField
        recipe="select"
        title="Established contact channel"
        value={channel}
        onChanged={(value) => setChannel(value ?? "")}
        inputMode={pending ? "inactive" : "editable"}
        {...selectOptions([{value: "whatsapp", label: "WhatsApp"}, {value: "email", label: "Email"}, {value: "other", label: "Other"}])}
      />
      <CatchStack direction="row" gap={8} wrap>
        <CatchButton label="Accept lead" onPressed={pending ? null : submitForm} type="submit" size="sm" variant="secondary" />
        <CatchButton label="Decline" onPressed={pending ? null : () => void save("decide", {
        organizerId: lead.organizer.organizerId, expectedRevision: lead.assignment.revision,
        decision: "decline", channel: null, relationshipContext: relationship.trim() || null})} size="sm" variant="secondary" />
      </CatchStack>
    </CatchStack></CatchForm>}
    {lead.assignment.status === "accepted" && <CatchForm onSubmit={(e) => {
      e.preventDefault(); const date = new Date(`${reviewAt}:00.000Z`);
      if (!Number.isFinite(date.getTime())) return;
      void save("update", {organizerId: lead.organizer.organizerId,
        expectedRevision: lead.assignment.revision, relationshipContext: relationship.trim() || null,
        channel, nextAction: nextAction.trim(), reviewAt: date.toISOString()});
    }}><CatchStack gap={12}>
      <CatchField
        recipe="input"
        maxLines={3}
        title="Your relationship context (self-reported)"
        value={relationship}
        onChanged={setRelationship}
        inputMode={pending ? "inactive" : "editable"}
      />
      <CatchField
        recipe="select"
        title="Established contact channel"
        value={channel}
        onChanged={(value) => setChannel(value ?? "")}
        inputMode={pending ? "inactive" : "editable"}
        {...selectOptions([{value: "whatsapp", label: "WhatsApp"}, {value: "email", label: "Email"}, {value: "other", label: "Other"}])}
      />
      <CatchField
        recipe="input"
        title="Next action"
        value={nextAction}
        onChanged={setNextAction}
        inputMode={pending ? "inactive" : "editable"}
      />
      <CatchField
        recipe="input"
        title="Review at (UTC)"
        value={reviewAt}
        onChanged={setReviewAt}
        inputMode={pending ? "inactive" : "editable"}
        keyboardType="datetime"
      />
      <CatchStack direction="row"><CatchButton label="Save private next step" onPressed={pending || !nextAction.trim() || !reviewAt ? null : submitForm} type="submit" size="sm" variant="secondary" /></CatchStack>
      <CatchText tone="secondary" as="p" variant="body-small">Saving context or a next step does not send outreach, claim or publish this organizer.</CatchText>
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
