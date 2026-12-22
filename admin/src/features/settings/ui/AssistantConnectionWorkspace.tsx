import {
  CatchButton, CatchCheckboxInput, CatchEmptyState, CatchField, CatchIndexRow, CatchSection, CatchStack, CatchText,
} from "@catch/web-ui";
import {useState} from "react";
import type {
  AssistantConnectionRequest, AssistantOrganizer, AssistantPermission,
} from "../api/assistantConnectionRepository";
import type {AssistantConnectionController} from "../controllers/useAssistantConnectionController";

type Assistant = AssistantConnectionRequest["assistants"][number];

const permissions: Array<{id: AssistantPermission; label: string; description: string}> = [
  {id: "send", label: "Send approved messages",
    description: "Takes messages someone has approved from the outreach queue, within the daily limit, and reports each one. With only this ticked, it also logs replies to the messages it sent."},
  {id: "draft", label: "Draft messages",
    description: "Writes outreach for the organizers you name. A person approves every message before it can be sent."},
  {id: "demo", label: "Prepare demos",
    description: "Fills in a demo page and forms for the organizers you name. You review each one before it goes out."},
  {id: "records", label: "Read and update Sales records",
    description: "Reads and updates deals, tasks and activity for the organizers you name. It never sees emails or phone numbers."},
];

function delegationLine(assistant: Assistant): string {
  const delegation = assistant.delegation;
  if (!delegation) return "Its access has ended. Choose what it may do.";
  const scope = delegation.organizers === "queue" ? "the whole outreach queue" :
    `${delegation.organizers} organizer${delegation.organizers === 1 ? "" : "s"}`;
  const until = new Intl.DateTimeFormat("en-IN", {day: "numeric", month: "short"}).format(new Date(delegation.expiresAt));
  return `Keeps its access: ${delegation.allowedActions.length} actions on ${scope}, until ${until}`;
}

/** The organizers an assistant is limited to: the chosen ones, and a search to add more. */
function OrganizerPicker({controller, chosen, onChanged}: {
  controller: AssistantConnectionController; chosen: AssistantOrganizer[]; onChanged: (next: AssistantOrganizer[]) => void;
}) {
  const {organizers, organizerQuery, setOrganizerQuery} = controller;
  const found = (organizers.data ?? []).filter((row) => !chosen.some((entry) => entry.organizerId === row.organizerId));
  return (
    <CatchStack gap={12}>
      <CatchText as="p" variant="body-small" tone="secondary">
        Name the organizers it may work on, up to 30. Everything you ticked is limited to them.
      </CatchText>
      {chosen.map((organizer) => (
        <CatchIndexRow key={organizer.organizerId} title={organizer.name} titleVariant="bodyM" subtitle={organizer.city ?? undefined}
          action={{label: "Remove", onPressed: () => onChanged(chosen.filter((entry) => entry !== organizer))}} />
      ))}
      {chosen.length < 30 ? <CatchField recipe="input" title="Search organizers" value={organizerQuery} onChanged={setOrganizerQuery}
        inputHint="Organizer name" /> : null}
      {organizers.isError ? <CatchText as="p" variant="body-small" tone="secondary">Organizers couldn't be loaded. Try the search again.</CatchText> : null}
      {organizers.data && !found.length ? <CatchText as="p" variant="body-small" tone="secondary">No other organizers in Sales match.</CatchText> : null}
      {chosen.length < 30 ? found.slice(0, 5).map((organizer) => (
        <CatchIndexRow key={organizer.organizerId} title={organizer.name} titleVariant="bodyM" subtitle={organizer.city ?? undefined}
          action={{label: "Add", onPressed: () => {
            onChanged([...chosen, organizer]);
            setOrganizerQuery("");
          }}} />
      )) : null}
    </CatchStack>
  );
}

/** The Owner's answer to one connecting app: which account it acts as and what that account may do. */
function ConnectionRequest({controller, data}: {controller: AssistantConnectionController; data: AssistantConnectionRequest}) {
  const [clientId, setClientId] = useState<string | null>(null);
  const [ticked, setTicked] = useState<AssistantPermission[]>([]);
  const [chosen, setChosen] = useState<AssistantOrganizer[]>([]);
  const existing = data.assistants.find((assistant) => assistant.clientId === clientId);
  const keepsAccess = Boolean(existing?.delegation);
  const needsOrganizers = ticked.some((permission) => permission !== "send");
  const ready = keepsAccess || (ticked.length > 0 && (!needsOrganizers || chosen.length > 0));
  const approve = () => void controller.answer("approve", {
    ...(clientId ? {clientId} : {}),
    ...(keepsAccess ? {} : {access: {permissions: ticked,
      ...(needsOrganizers ? {organizerIds: chosen.map((organizer) => organizer.organizerId)} : {})}}),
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
              status={clientId === null ? "Chosen" : undefined} selected={clientId === null} onTap={() => setClientId(null)} />
            {data.assistants.map((assistant) => (
              <CatchIndexRow key={assistant.clientId} title={assistant.displayName} titleVariant="bodyM"
                subtitle={delegationLine(assistant)} status={clientId === assistant.clientId ? "Chosen" : undefined} selected={clientId === assistant.clientId}
                onTap={() => setClientId(assistant.clientId)} />
            ))}
          </CatchStack>
        ) : null}
        {keepsAccess ? null : (
          <CatchStack gap={12}>
            <CatchText as="h3" variant="body-small">What may it do?</CatchText>
            {permissions.map(({id, label, description}) => (
              <CatchCheckboxInput key={id} label={label} description={description} value={ticked.includes(id)}
                onChanged={(on) => setTicked(on ? [...ticked, id] : ticked.filter((entry) => entry !== id))} />
            ))}
            {needsOrganizers ? <OrganizerPicker controller={controller} chosen={chosen} onChanged={setChosen} /> : null}
            <CatchText as="p" variant="body-small" tone="secondary">
              Its access lasts 90 days. After that it stops working until you give it access again.
            </CatchText>
          </CatchStack>
        )}
        <CatchButton label="Approve" onPressed={ready && !controller.isSaving ? approve : null} />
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
