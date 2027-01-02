import {monthDay, readerTimeZone} from "@catch/web-data/dates";
import {
  CatchButton, CatchEmptyState, CatchIndexRow, CatchSection, CatchStack, CatchText,
} from "@catch/web-ui";
import {useState} from "react";
import {errorText} from "../../../shared/errors/errorText";
import type {AssistantConnectionRequest} from "../api/assistantConnectionRepository";
import type {AssistantConnectionController} from "../controllers/useAssistantConnectionController";
import {accessChoiceReady, accessFrom, AssistantAccessWorkspace, emptyAccessChoice} from "./AssistantAccessWorkspace";
import {adminPermissionsLine} from "../model/assistantAccessCopy";

type Assistant = AssistantConnectionRequest["assistants"][number];

function delegationLine(assistant: Assistant): string {
  const delegation = assistant.delegation;
  if (!delegation) return "Its access has ended. Choose what it may do.";
  const scope = delegation.organizers === "all" ? "every host in Sales" :
    delegation.organizers === "queue" ? "the whole outreach queue" :
      delegation.organizers === "assigned" ? "the hosts assigned to you" :
        `${delegation.organizers} host${delegation.organizers === 1 ? "" : "s"}`;
  const until = monthDay(delegation.expiresAt, readerTimeZone);
  const keeps = [delegation.allowedActions.length ? `${delegation.allowedActions.length} Sales actions on ${scope}` : null,
    adminPermissionsLine(delegation.adminPermissions)].filter(Boolean).join(", and ");
  return `Keeps its access: ${keeps}, until ${until}`;
}

/** The person's answer to one connecting app: which account it uses and what that account may do for them. */
function ConnectionRequest({controller, data, roles}: {
  controller: AssistantConnectionController; data: AssistantConnectionRequest; roles: readonly string[];
}) {
  const isOwner = roles.includes("adminOwner");
  const [clientId, setClientId] = useState<string | null>(null);
  const [choice, setChoice] = useState(emptyAccessChoice);
  const [changing, setChanging] = useState(false);
  const existing = data.assistants.find((assistant) => assistant.clientId === clientId);
  const keepsAccess = Boolean(existing?.delegation) && !changing;
  const choose = (assistant: Assistant | null) => {
    setClientId(assistant?.clientId ?? null);
    setChanging(false);
    setChoice(emptyAccessChoice);
  };
  if (controller.askedOwner) {
    return <CatchEmptyState title="Sent to the Owner" message={`They'll see what ${data.clientName} may do and who it acts for. ` +
      "Once they approve, start the connection again from the app and choose this assistant."} />;
  }
  const approve = () => void controller.answer("approve", {
    ...(clientId ? {clientId} : {}),
    ...(keepsAccess ? {} : {access: accessFrom(choice)}),
  });
  return (
    <CatchSection title={`Connect ${data.clientName}`}>
      <CatchStack gap={16}>
        <CatchText as="p" variant="body-small" tone="secondary">
          The app calls itself “{data.clientName}” and your answer goes to {data.redirectHost}. It acts for you with its
          own assistant account, and only within what you tick here and your own roles.
        </CatchText>
        {data.assistants.length ? (
          <CatchStack gap={12}>
            <CatchIndexRow title="A new assistant account" titleVariant="body-small" subtitle={isOwner ? "Approving creates it" : "The Owner approves it first"}
              status={clientId === null ? "Chosen" : undefined} selected={clientId === null} onTap={() => choose(null)} />
            {data.assistants.map((assistant) => (
              <CatchIndexRow key={assistant.clientId} title={assistant.displayName} titleVariant="body-small"
                subtitle={delegationLine(assistant)} status={clientId === assistant.clientId ? "Chosen" : undefined} selected={clientId === assistant.clientId}
                onTap={() => choose(assistant)} />
            ))}
          </CatchStack>
        ) : null}
        {keepsAccess ? <CatchButton label="Change its access" variant="secondary" size="sm" onPressed={() => {
          // It starts from what the assistant does today, so nothing widens unseen.
          const named = existing?.delegation?.namedOrganizers ?? [];
          setChoice({permissions: existing?.delegation?.permissions ?? [],
            adminPermissions: existing?.delegation?.adminPermissions ?? [], organizers: named.length ?
            named.map(({organizerId, name}) => ({organizerId, name: name ?? organizerId, city: null})) : null});
          setChanging(true);
        }} /> : <AssistantAccessWorkspace roles={roles} value={choice} onChanged={setChoice} />}
        <CatchButton label={isOwner || keepsAccess ? "Approve" : "Ask the Owner"} onPressed={(keepsAccess || accessChoiceReady(choice)) && !controller.isSaving ? approve : null} />
        <CatchButton label="Deny" variant="secondary" onPressed={controller.isSaving ? null : () => void controller.answer("deny")} />
      </CatchStack>
    </CatchSection>
  );
}

/**
 * Settings → Assistants. An assistant app connecting to the Admin MCP address
 * lands here. The person it will act for ticks what it may do. The Owner's
 * approval creates its account; anyone else's choice goes to the Owner first.
 */
export function AssistantConnectionWorkspace({controller, mcpUrl, requestId, roles}: {
  controller: AssistantConnectionController; mcpUrl: string; requestId: string | null; roles: readonly string[];
}) {
  const {request} = controller;
  if (requestId === null) {
    return (
      <CatchSection title="Connect an assistant">
        <CatchStack gap={12}>
          <CatchText as="p" variant="body-small" tone="secondary">
            To connect an assistant app, add this address to it as a custom connector. Its approval
            opens here. It acts for you, and can do only what you could.
          </CatchText>
          <CatchIndexRow title={mcpUrl} titleVariant="body-small" subtitle="Admin MCP address" />
        </CatchStack>
      </CatchSection>
    );
  }
  if (request.isPending) return <CatchText as="p" variant="body-small" tone="secondary">Loading the connection request…</CatchText>;
  if (request.isError || !request.data) {
    return <CatchEmptyState title="This connection request could not be opened"
      message={[errorText(request.error, ""), "If trying again doesn't help, start the connection again from the assistant app."].filter(Boolean).join(" ")}
      actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={() => void request.refetch()} />} />;
  }
  return <ConnectionRequest controller={controller} data={request.data} roles={roles} />;
}
