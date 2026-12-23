import {
  CatchButton, CatchDialog, CatchEmptyState, CatchIndexRow, CatchSection, CatchSheet, CatchText,
} from "@catch/web-ui";
import {useState} from "react";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {AssistantPermission, ConnectedAssistant} from "../api/assistantConnectionRepository";
import type {ConnectedAssistantsController} from "../controllers/useConnectedAssistantsController";
import {accessChoiceReady, accessFrom, AssistantAccessWorkspace, type AssistantAccessChoice} from "./AssistantAccessWorkspace";

const permissionLabels: Record<AssistantPermission, string> = {
  send: "send approved messages", draft: "draft messages", demo: "prepare demos",
  records: "read and update Sales records",
};

const nameOf = (assistant: ConnectedAssistant) => assistant.appName ?? assistant.clientId;

/** "Can send approved messages and draft messages for Example Run Club". */
function accessLine({permissions, otherActions, organizers}: ConnectedAssistant): string {
  const list = new Intl.ListFormat("en", {type: "conjunction"});
  const may = permissions.map((permission) => permissionLabels[permission]);
  if (otherActions.length) may.push(`${otherActions.length} other action${otherActions.length === 1 ? "" : "s"}`);
  if (!may.length) return "It has no access. Connect it again from the app.";
  const scope = organizers === "all" ? "every host in Sales" : organizers === "queue" ? "the whole outreach queue" :
    organizers.length > 3 ? `${organizers.length} hosts` :
      list.format(organizers.map((organizer) => organizer.name ?? organizer.organizerId));
  return `Can ${list.format(may)} for ${scope}`;
}

const activityLine = (assistant: ConnectedAssistant) => assistant.connected ?
  `Last active ${shortDateLabel(assistant.lastActiveAt)}` :
  "No app is signed in. Connect it again from the app to use it.";

const statusLine = ({ended, expiresAt}: ConnectedAssistant) => expiresAt === null ? undefined :
  `${ended ? "Ended" : "Until"} ${shortDateLabel(expiresAt)}`;

/** Access given before it could do more: nothing widens until the Owner says so. */
const widerLine = ({missingActions, organizers}: ConnectedAssistant) => organizers === "queue" ?
  "Change its access to let it work on every host" :
  missingActions.length ? "Change its access to allow what these permissions have gained since" : null;

/** What the assistant may do from now on, starting from what it does today. */
function ChangeAccessSheet({assistant, controller, onClose}: {
  assistant: ConnectedAssistant; controller: ConnectedAssistantsController; onClose: () => void;
}) {
  const [choice, setChoice] = useState<AssistantAccessChoice>({permissions: assistant.permissions,
    organizers: Array.isArray(assistant.organizers) && assistant.organizers.length ? assistant.organizers.map(({organizerId, name}) =>
      ({organizerId, name: name ?? organizerId, city: null})) : null});
  const save = async () => {
    const {clientId, delegationId} = assistant;
    if (await controller.update({clientId, decision: "change", ...(delegationId ? {delegationId} : {}), access: accessFrom(choice)})) onClose();
  };
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title={`What ${nameOf(assistant)} may do`} subtitle="Settings · Assistants"
      footer={<CatchButton fullWidth label="Give this access for 90 days"
        onPressed={accessChoiceReady(choice) && !controller.isSaving ? () => void save() : null} />}>
      <AssistantAccessWorkspace value={choice} onChanged={setChoice} />
    </CatchSheet>
  );
}

/** Every assistant with access to Sales: what it may do and until when, with Renew, Change access and Revoke. */
export function ConnectedAssistantsWorkspace({controller}: {controller: ConnectedAssistantsController}) {
  const {assistants, update, isSaving} = controller;
  const [revoking, setRevoking] = useState<ConnectedAssistant | null>(null);
  const [changing, setChanging] = useState<ConnectedAssistant | null>(null);
  const actions = (assistant: ConnectedAssistant) => {
    const {clientId, delegationId} = assistant;
    return (
      <>
        {delegationId ? <CatchButton label="Renew for 90 days" semanticsLabel={`Renew ${nameOf(assistant)} for 90 days`}
          size="sm" variant="secondary"
          onPressed={isSaving ? null : () => void update({clientId, decision: "renew", delegationId})} /> : null}
        <CatchButton label="Change access" semanticsLabel={`Change what ${nameOf(assistant)} may do`} size="sm" variant="secondary"
          onPressed={isSaving ? null : () => setChanging(assistant)} />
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
        {assistants.data?.length === 0 ? (
          <CatchText as="p" variant="body-small" tone="secondary">No assistant has access to Sales.</CatchText>
        ) : null}
        {assistants.data?.map((assistant) => (
          <CatchIndexRow key={assistant.clientId} density="regular" title={nameOf(assistant)} status={statusLine(assistant)}
            body={accessLine(assistant)} meta={[activityLine(assistant), widerLine(assistant)].filter(Boolean).join(" · ")} footer={actions(assistant)} />
        ))}
      </CatchSection>
      {changing ? <ChangeAccessSheet key={changing.clientId} assistant={changing} controller={controller} onClose={() => setChanging(null)} /> : null}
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
