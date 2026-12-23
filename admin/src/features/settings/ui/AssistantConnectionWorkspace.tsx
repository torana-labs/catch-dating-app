import {
  CatchButton, CatchEmptyState, CatchIndexRow, CatchSection, CatchStack, CatchText,
} from "@catch/web-ui";
import {useState} from "react";
import type {AssistantConnectionRequest} from "../api/assistantConnectionRepository";
import type {AssistantConnectionController} from "../controllers/useAssistantConnectionController";
import {accessChoiceReady, accessFrom, AssistantAccessWorkspace, emptyAccessChoice} from "./AssistantAccessWorkspace";

type Assistant = AssistantConnectionRequest["assistants"][number];

function delegationLine(assistant: Assistant): string {
  const delegation = assistant.delegation;
  if (!delegation) return "Its access has ended. Choose what it may do.";
  const scope = delegation.organizers === "all" ? "every host in Sales" :
    delegation.organizers === "queue" ? "the whole outreach queue" :
      `${delegation.organizers} host${delegation.organizers === 1 ? "" : "s"}`;
  const until = new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short"}).format(new Date(delegation.expiresAt));
  return `Keeps its access: ${delegation.allowedActions.length} actions on ${scope}, until ${until}`;
}

/** The Owner's answer to one connecting app: which account it acts as and what that account may do. */
function ConnectionRequest({controller, data}: {controller: AssistantConnectionController; data: AssistantConnectionRequest}) {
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
  const approve = () => void controller.answer("approve", {
    ...(clientId ? {clientId} : {}),
    ...(keepsAccess ? {} : {access: accessFrom(choice)}),
  });
  return (
    <CatchSection title={`Connect ${data.clientName}`}>
      <CatchStack gap={16}>
        <CatchText as="p" variant="body-small" tone="secondary">
          The app calls itself “{data.clientName}” and your answer goes to {data.redirectHost}. It gets its own
          assistant account, never your Admin access.
        </CatchText>
        {data.assistants.length ? (
          <CatchStack gap={12}>
            <CatchIndexRow title="A new assistant account" titleVariant="bodyM" subtitle="Approving creates it"
              status={clientId === null ? "Chosen" : undefined} selected={clientId === null} onTap={() => choose(null)} />
            {data.assistants.map((assistant) => (
              <CatchIndexRow key={assistant.clientId} title={assistant.displayName} titleVariant="bodyM"
                subtitle={delegationLine(assistant)} status={clientId === assistant.clientId ? "Chosen" : undefined} selected={clientId === assistant.clientId}
                onTap={() => choose(assistant)} />
            ))}
          </CatchStack>
        ) : null}
        {keepsAccess ? <CatchButton label="Change its access" variant="secondary" size="sm" onPressed={() => {
          // It starts from what the assistant does today, so nothing widens unseen.
          const named = existing?.delegation?.namedOrganizers ?? [];
          setChoice({permissions: existing?.delegation?.permissions ?? [], organizers: named.length ?
            named.map(({organizerId, name}) => ({organizerId, name: name ?? organizerId, city: null})) : null});
          setChanging(true);
        }} /> : <AssistantAccessWorkspace value={choice} onChanged={setChoice} />}
        <CatchButton label="Approve" onPressed={(keepsAccess || accessChoiceReady(choice)) && !controller.isSaving ? approve : null} />
        <CatchButton label="Deny" variant="secondary" onPressed={controller.isSaving ? null : () => void controller.answer("deny")} />
      </CatchStack>
    </CatchSection>
  );
}

/**
 * Settings → Assistants. An assistant app connecting to the
 * Sales MCP address lands here; the Owner ticks what it may do, and approving
 * creates its account, or turns it away.
 */
export function AssistantConnectionWorkspace({controller, mcpUrl, requestId}: {
  controller: AssistantConnectionController; mcpUrl: string; requestId: string | null;
}) {
  const {request} = controller;
  if (requestId === null) {
    return (
      <CatchSection title="Connect an assistant">
        <CatchStack gap={12}>
          <CatchText as="p" variant="body-small" tone="secondary">
            To connect an assistant app, add this address to it as a custom connector. Its approval opens here.
          </CatchText>
          <CatchIndexRow title={mcpUrl} titleVariant="bodyM" subtitle="Sales MCP address" />
        </CatchStack>
      </CatchSection>
    );
  }
  if (request.isPending) return <CatchText as="p" variant="body-small" tone="secondary">Loading the connection request…</CatchText>;
  if (request.isError || !request.data) {
    return <CatchEmptyState title="This connection request can't be answered"
      message="It has expired or was already answered. Start the connection again from the assistant app." />;
  }
  return <ConnectionRequest controller={controller} data={request.data} />;
}
