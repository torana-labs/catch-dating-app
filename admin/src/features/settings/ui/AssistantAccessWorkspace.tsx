import {CatchCheckboxInput, CatchField, CatchIndexRow, CatchStack, CatchText} from "@catch/web-ui";
import type {AssistantAccess, AssistantOrganizer, AssistantPermission} from "../api/assistantConnectionRepository";
import {useAssistantOrganizerSearch} from "../controllers/useAssistantOrganizerSearch";

/** The access being chosen. `organizers` is null while it covers every host. */
export interface AssistantAccessChoice {
  permissions: AssistantPermission[];
  organizers: AssistantOrganizer[] | null;
}

const permissions: Array<{id: AssistantPermission; label: string; description: string}> = [
  {id: "send", label: "Send approved messages",
    description: "Takes messages someone has approved, within the daily limit, and reports each one. It also logs what it sent elsewhere and the replies."},
  {id: "draft", label: "Draft messages",
    description: "Writes outreach. A person approves every message before it can be sent."},
  {id: "demo", label: "Prepare demos",
    description: "Fills in a demo page and forms. You review each one before it goes out."},
  {id: "records", label: "Read and update Sales records",
    description: "Finds and adds hosts and people, and updates deals, tasks and activity. It never sees emails, phone numbers or people's own handles."},
];

export const emptyAccessChoice: AssistantAccessChoice = {permissions: [], organizers: null};

/** Something is ticked, and a limit to certain hosts names at least one. */
export const accessChoiceReady = ({permissions: ticked, organizers}: AssistantAccessChoice) =>
  ticked.length > 0 && organizers?.length !== 0;

export const accessFrom = ({permissions: ticked, organizers}: AssistantAccessChoice): AssistantAccess => ({
  permissions: ticked, ...(organizers ? {organizerIds: organizers.map((organizer) => organizer.organizerId)} : {}),
});

/** The only hosts an assistant may work on: the chosen ones, and a search to add more. */
function OrganizerPicker({chosen, onChanged}: {chosen: AssistantOrganizer[]; onChanged: (next: AssistantOrganizer[]) => void}) {
  const {organizers, query, setQuery} = useAssistantOrganizerSearch();
  const found = (organizers.data ?? []).filter((row) => !chosen.some((entry) => entry.organizerId === row.organizerId));
  return (
    <CatchStack gap={12}>
      {chosen.map((organizer) => (
        <CatchIndexRow key={organizer.organizerId} title={organizer.name} titleVariant="bodyM" subtitle={organizer.city ?? undefined}
          action={{label: "Remove", onPressed: () => onChanged(chosen.filter((entry) => entry !== organizer))}} />
      ))}
      {chosen.length < 30 ? <CatchField recipe="input" title="Search hosts" value={query} onChanged={setQuery}
        inputHint="Host name" helperText="Up to 30 hosts" /> : null}
      {organizers.isError ? <CatchText as="p" variant="body-small" tone="secondary">Hosts couldn't be loaded. Try the search again.</CatchText> : null}
      {organizers.data && !found.length ? <CatchText as="p" variant="body-small" tone="secondary">No other hosts in Sales match.</CatchText> : null}
      {chosen.length < 30 ? found.slice(0, 5).map((organizer) => (
        <CatchIndexRow key={organizer.organizerId} title={organizer.name} titleVariant="bodyM" subtitle={organizer.city ?? undefined}
          action={{label: "Add", onPressed: () => {
            onChanged([...chosen, organizer]);
            setQuery("");
          }}} />
      )) : null}
    </CatchStack>
  );
}

/** What an assistant may do, on every Sales host unless the Owner limits it to some. */
export function AssistantAccessWorkspace({value, onChanged}: {
  value: AssistantAccessChoice; onChanged: (next: AssistantAccessChoice) => void;
}) {
  const {permissions: ticked, organizers} = value;
  return (
    <CatchStack gap={12}>
      <CatchText as="h3" variant="body-small">What may it do?</CatchText>
      {permissions.map(({id, label, description}) => (
        <CatchCheckboxInput key={id} label={label} description={description} value={ticked.includes(id)}
          onChanged={(on) => onChanged({...value, permissions: on ? [...ticked, id] : ticked.filter((entry) => entry !== id)})} />
      ))}
      {organizers === null ? (
        <CatchIndexRow title="Works on every host in Sales" titleVariant="bodyM" subtitle="Including the ones it adds"
          action={{label: "Limit to some", onPressed: () => onChanged({...value, organizers: []})}} />
      ) : <>
        <CatchIndexRow title="Works only on the hosts below" titleVariant="bodyM" subtitle="It can't find or add any others"
          action={{label: "Cover every host", onPressed: () => onChanged({...value, organizers: null})}} />
        <OrganizerPicker chosen={organizers} onChanged={(next) => onChanged({...value, organizers: next})} />
      </>}
      <CatchText as="p" variant="body-small" tone="secondary">
        Its access lasts 90 days. After that it stops working until you give it access again.
      </CatchText>
    </CatchStack>
  );
}
