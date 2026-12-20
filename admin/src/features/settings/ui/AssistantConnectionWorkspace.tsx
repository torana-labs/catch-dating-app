import {
  CatchButton, CatchEmptyState, CatchGap, CatchIndexRow, CatchLegacyText, CatchSection,
} from "@catch/web-ui";
import {useState} from "react";
import type {AssistantConnectionRequest} from "../api/assistantConnectionRepository";
import type {AssistantConnectionController} from "../controllers/useAssistantConnectionController";

function delegationLine(assistant: AssistantConnectionRequest["assistants"][number]): string {
  const delegation = assistant.delegation;
  if (!delegation) return "No active delegation, so it could do nothing yet";
  const scope = delegation.organizers === "queue" ? "the whole outreach queue" :
    `${delegation.organizers} host${delegation.organizers === 1 ? "" : "s"}`;
  const until = new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short"}).format(new Date(delegation.expiresAt));
  return `${delegation.allowedActions.length} actions on ${scope}, until ${until}`;
}

/**
 * Settings → Assistants. An assistant app connecting to the
 * Sales MCP address lands here; the Owner picks which assistant account it
 * acts as, or turns it away.
 */
export function AssistantConnectionWorkspace({controller, mcpUrl, requestId}: {
  controller: AssistantConnectionController; mcpUrl: string; requestId: string | null;
}) {
  const [clientId, setClientId] = useState<string | null>(null);
  const {request} = controller;
  if (requestId === null) {
    return (
      <CatchSection title="Assistants" container="tile">
        <CatchGap size="related">
          <CatchLegacyText as="p" variant="supporting">
            To connect an assistant app, add this address to it as a custom connector. Its approval opens here.
          </CatchLegacyText>
          <CatchIndexRow title={mcpUrl} titleVariant="bodyM" subtitle="Sales MCP address" />
        </CatchGap>
      </CatchSection>
    );
  }
  if (request.isPending) return <CatchLegacyText as="p" variant="supporting">Loading the connection request…</CatchLegacyText>;
  if (request.isError || !request.data) {
    return <CatchEmptyState title="This connection request can't be answered"
      message="It has expired or was already answered. Start the connection again from the assistant app." />;
  }
  const data = request.data;
  const choices = data.assistants;
  return (
    <CatchSection title={`Connect ${data.clientName}`} note={`Sends the answer to ${data.redirectHost}`} container="tile">
      <CatchGap size="formField">
        <CatchLegacyText as="p" variant="supporting">
          The app calls itself “{data.clientName}”. It will act as the assistant account you choose, with only that
          account's current delegation. It never gets your Admin access, and you can end it by deactivating the account.
        </CatchLegacyText>
        {choices.length ? (
          <CatchGap size="related">
            {choices.map((assistant) => (
              <CatchIndexRow key={assistant.clientId} title={assistant.displayName} titleVariant="bodyM"
                subtitle={delegationLine(assistant)} selected={clientId === assistant.clientId}
                onTap={() => setClientId(assistant.clientId)} />
            ))}
          </CatchGap>
        ) : <CatchEmptyState title="No assistant accounts" message="Register an assistant account first, then connect again." />}
        <CatchButton label="Approve" onPressed={clientId && !controller.isSaving ?
          () => void controller.answer("approve", clientId) : null} />
        <CatchButton label="Deny" variant="secondary" onPressed={controller.isSaving ? null : () => void controller.answer("deny")} />
      </CatchGap>
    </CatchSection>
  );
}
