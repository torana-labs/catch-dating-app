import {
  CatchButton, CatchDialog, CatchEmptyState, CatchIndexRow, CatchSection, CatchSheet, CatchStack, CatchText,
} from "@catch/web-ui";
import {useState} from "react";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {
  AssistantActivityEntry, AssistantPermission, ConnectedAssistant,
} from "../api/assistantConnectionRepository";
import {useAssistantActivity} from "../controllers/useAssistantActivity";
import type {ConnectedAssistantsController} from "../controllers/useConnectedAssistantsController";
import {accessChoiceReady, accessFrom, AssistantAccessWorkspace, type AssistantAccessChoice} from "./AssistantAccessWorkspace";
import {adminPermissionsLine} from "../model/assistantAccessCopy";

const permissionLabels: Record<AssistantPermission, string> = {
  send: "send approved messages", draft: "draft messages", demo: "prepare demos",
  records: "read and update Sales records",
};

const nameOf = (assistant: ConnectedAssistant) => assistant.appName ?? assistant.clientId;

/** "Can send approved messages and draft messages for Example Run Club. In Admin: Review listings". */
function accessLine({permissions, adminPermissions, otherActions, organizers}: ConnectedAssistant): string {
  const admin = adminPermissionsLine(adminPermissions);
  const list = new Intl.ListFormat("en", {type: "conjunction"});
  const may = permissions.map((permission) => permissionLabels[permission]);
  if (otherActions.length) may.push(`${otherActions.length} other action${otherActions.length === 1 ? "" : "s"}`);
  if (!may.length) return admin ? `In Admin: ${admin}` : "It has no access. Connect it again from the app.";
  const scope = organizers === "all" ? "every host in Sales" : organizers === "queue" ? "the whole outreach queue" :
    organizers === "assigned" ? "the hosts assigned to them" : organizers.length > 3 ? `${organizers.length} hosts` :
      list.format(organizers.map((organizer) => organizer.name ?? organizer.organizerId));
  return `Can ${list.format(may)} for ${scope}${admin ? `. In Admin: ${admin}` : ""}`;
}

const activityLine = (assistant: ConnectedAssistant) => assistant.connected ?
  `Last active ${shortDateLabel(assistant.lastActiveAt)}` :
  "No app is signed in. Connect it again from the app to use it.";

const statusLine = ({ended, expiresAt}: ConnectedAssistant) => expiresAt === null ? undefined :
  `${ended ? "Ended" : "Until"} ${shortDateLabel(expiresAt)}`;

const personLine = ({person}: ConnectedAssistant, currentUserUid: string | null) =>
  person === null || person.uid === currentUserUid ? null : `Acts for ${person.name}`;

/** Access given before it could do more: nothing widens until the Owner says so. */
const widerLine = ({missingActions, organizers}: ConnectedAssistant) => organizers === "queue" ?
  "Change its access to let it work on every host" :
  missingActions.length ? "Change its access to allow what these permissions have gained since" : null;

/** What the assistant may do from now on, starting from what it does today. */
function ChangeAccessSheet({assistant, controller, roles, onClose}: {
  assistant: ConnectedAssistant; controller: ConnectedAssistantsController; roles: readonly string[]; onClose: () => void;
}) {
  const [choice, setChoice] = useState<AssistantAccessChoice>({permissions: assistant.permissions,
    adminPermissions: assistant.adminPermissions,
    organizers: Array.isArray(assistant.organizers) && assistant.organizers.length ? assistant.organizers.map(({organizerId, name}) =>
      ({organizerId, name: name ?? organizerId, city: null})) : null});
  const save = async () => {
    const {clientId, delegationId} = assistant;
    if (await controller.update({clientId, decision: "change", ...(delegationId ? {delegationId} : {}), access: accessFrom(choice)})) onClose();
  };
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title={`What ${nameOf(assistant)} may do`} subtitle="Settings · Assistants"
      footer={<CatchButton fullWidth label={roles.includes("adminOwner") ? "Give this access for 90 days" : "Ask the Owner for this access"}
        onPressed={accessChoiceReady(choice) && !controller.isSaving ? () => void save() : null} />}>
      <AssistantAccessWorkspace roles={roles} value={choice} onChanged={setChoice} />
    </CatchSheet>
  );
}

const outcomes: Record<AssistantActivityEntry["outcome"], string> = {
  done: "Looked up", previewed: "Previewed", saved: "Saved", asked: "Asked for approval",
  approved: "Approved", declined: "Declined", refused: "Refused", failed: "Failed",
};
const timeLabel = (at: string) => new Intl.DateTimeFormat("en-IN",
  {day: "numeric", month: "short", hour: "numeric", minute: "2-digit"}).format(new Date(at));

/** "hosts.settleDuplicate" reads "Hosts: settle duplicate". */
function actionLabel(action: string): string {
  const [subject = "", ...rest] = action.split(/[.:]/u)
    .map((part) => part.replace(/([a-z])([A-Z])/gu, "$1 $2").replace(/[-_]/gu, " ").toLowerCase());
  const label = subject.charAt(0).toUpperCase() + subject.slice(1);
  return rest.length ? `${label}: ${rest.join(", ")}` : label;
}

/** Every call an assistant made in the last 30 days, and what became of its requests. */
function AssistantActivitySheet({clientId, name, onClose}: {clientId: string; name: string; onClose: () => void}) {
  const {entries, pages} = useAssistantActivity(clientId);
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title={`What ${name} did`} subtitle="The last 30 days">
      <CatchStack gap={12}>
        {pages.isPending ? <CatchText as="p" variant="body-small" tone="secondary">Loading what it did…</CatchText> : null}
        {pages.isError ? <CatchEmptyState title="This couldn't be loaded" message="Check your connection and try again."
          actions={<CatchButton label="Try again" variant="secondary" onPressed={() => void pages.refetch()} />} /> : null}
        {pages.data && !entries.length ? <CatchText as="p" variant="body-small" tone="secondary">Nothing in the last 30 days.</CatchText> : null}
        {entries.map((entry) => (
          <CatchIndexRow key={entry.activityId} title={actionLabel(entry.action)} titleVariant="body-small"
            subtitle={timeLabel(entry.at)} status={outcomes[entry.outcome]} />
        ))}
        {pages.hasNextPage ? <CatchButton label="Show more" variant="secondary"
          onPressed={pages.isFetchingNextPage ? null : () => void pages.fetchNextPage()} /> : null}
      </CatchStack>
    </CatchSheet>
  );
}

/**
 * The assistants with access to Admin: what each may do, for whom and until
 * when, with Renew, Change access and Revoke. The Owner sees everyone's;
 * other staff see their own, and ask the Owner to renew or change them.
 */
export function ConnectedAssistantsWorkspace({controller, currentUserUid, roles}: {
  controller: ConnectedAssistantsController; currentUserUid: string | null; roles: readonly string[];
}) {
  const isOwner = roles.includes("adminOwner");
  const {assistants, update, isSaving} = controller;
  const [revoking, setRevoking] = useState<ConnectedAssistant | null>(null);
  const [showing, setShowing] = useState<ConnectedAssistant | null>(null);
  const [changing, setChanging] = useState<ConnectedAssistant | null>(null);
  const actions = (assistant: ConnectedAssistant) => {
    const {clientId, delegationId, person} = assistant;
    // What an assistant may do is chosen by the person it acts for.
    const isMine = person === null || person.uid === currentUserUid;
    return (
      <>
        {delegationId ? <CatchButton label={isOwner ? "Renew for 90 days" : "Ask to renew"} semanticsLabel={`Renew ${nameOf(assistant)} for 90 days`}
          size="sm" variant="secondary"
          onPressed={isSaving ? null : () => void update({clientId, decision: "renew", delegationId})} /> : null}
        {isMine ? <CatchButton label="Change access" semanticsLabel={`Change access for ${nameOf(assistant)}`} size="sm" variant="secondary"
          onPressed={isSaving ? null : () => setChanging(assistant)} /> : null}
        <CatchButton label="What it did" semanticsLabel={`What ${nameOf(assistant)} did`} size="sm" variant="secondary"
          onPressed={() => setShowing(assistant)} />
        <CatchButton label="Revoke" semanticsLabel={`Revoke ${nameOf(assistant)}`} size="sm" variant="secondary"
          onPressed={isSaving ? null : () => setRevoking(assistant)} />
      </>
    );
  };
  return (
    <>
      <CatchSection title="Connected assistants">
        {assistants.isPending ? <CatchText as="p" variant="body-small" tone="secondary">Loading assistants…</CatchText> : null}
        {assistants.isError ? (
          <CatchEmptyState title="Assistants couldn't be loaded" message="Check your connection and try again."
            actions={<CatchButton label="Try again" variant="secondary" onPressed={() => void assistants.refetch()} />} />
        ) : null}
        {assistants.data?.assistants.length === 0 ? (
          <CatchText as="p" variant="body-small" tone="secondary">{isOwner ? "No assistant has access to Admin." : "You haven't connected an assistant."}</CatchText>
        ) : null}
        {assistants.data?.waiting.map((request) => (
          <CatchIndexRow key={request.approvalId} density="regular" title={request.agentName} status="Waiting for the Owner"
            body="Once they approve, start the connection again from the app." />
        ))}
        {assistants.data?.assistants.map((assistant) => (
          <CatchIndexRow key={assistant.clientId} density="regular" title={nameOf(assistant)} status={statusLine(assistant)}
            body={accessLine(assistant)} meta={[personLine(assistant, currentUserUid), activityLine(assistant), widerLine(assistant)].filter(Boolean).join(" · ")} footer={actions(assistant)} />
        ))}
      </CatchSection>
      {changing ? <ChangeAccessSheet key={changing.clientId} assistant={changing} controller={controller} roles={roles} onClose={() => setChanging(null)} /> : null}
      {showing ? <AssistantActivitySheet clientId={showing.clientId} name={nameOf(showing)} onClose={() => setShowing(null)} /> : null}
      <CatchDialog open={revoking !== null} onClose={() => setRevoking(null)}
        title={`Revoke ${revoking ? nameOf(revoking) : "this assistant"}?`}
        message="It stops working at once and this can't be undone. To use it again, connect it from the app and approve it as a new assistant."
        cancel={{label: "Cancel", onPressed: () => setRevoking(null)}}
        confirm={{label: "Revoke", tone: "danger", onPressed: isSaving || !revoking ? null : () => {
          setRevoking(null);
          void update({clientId: revoking.clientId, decision: "revoke"});
        }}} />
    </>
  );
}
