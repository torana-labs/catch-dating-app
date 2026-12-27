import {CatchCheckboxInput, CatchField, CatchIndexRow, CatchStack, CatchText} from "@catch/web-ui";
import {adminAgentAreas} from "../../../generated/adminActionCatalog";
import type {AssistantAccess, AssistantOrganizer, AssistantPermission} from "../api/assistantConnectionRepository";
import {useAssistantOrganizerSearch} from "../controllers/useAssistantOrganizerSearch";

/** The access being chosen. `organizers` is null while it covers every host. */
export interface AssistantAccessChoice {
  permissions: AssistantPermission[];
  adminPermissions: string[];
  organizers: AssistantOrganizer[] | null;
}

const salesPermissions: Array<{id: AssistantPermission; label: string; description: string}> = [
  {id: "send", label: "Send approved messages",
    description: "Takes messages someone has approved, within the daily limit, and reports each one. It also logs what it sent elsewhere and the replies."},
  {id: "draft", label: "Draft messages",
    description: "Writes outreach. A person approves every message before it can be sent."},
  {id: "demo", label: "Prepare demos",
    description: "Fills in a demo page and forms. You review each one before it goes out."},
  {id: "records", label: "Read and update Sales records",
    description: "Finds and adds hosts and people, and updates deals, tasks and activity. It never sees emails, phone numbers or people's own handles."},
];
/** Sales staff work only on the hosts assigned to them. */
const assignedRecords = {id: "records" as const, label: "Read and update Sales records",
  description: "Updates deals, tasks, people and activity for the hosts assigned to you. It never sees emails, phone numbers or people's own handles."};

export const emptyAccessChoice: AssistantAccessChoice = {permissions: [], adminPermissions: [], organizers: null};

const isOwnerOrAdmin = (roles: readonly string[]) => roles.some((role) => role === "admin" || role === "adminOwner");

/** The areas someone with these roles could open to an assistant. */
export function assistantAreasFor(roles: readonly string[]) {
  const sales = isOwnerOrAdmin(roles) ? salesPermissions : roles.includes("salesStaff") ? [assignedRecords] : [];
  return adminAgentAreas.map((area) => ({id: area.id, title: area.title, sales: area.id === "sales" ? sales : [],
    permissions: area.permissions.filter((permission) => permission.roles.some((role) => roles.includes(role)))}))
    .filter((area) => area.sales.length || area.permissions.length);
}

/** Something is ticked, and a limit to certain hosts names at least one. */
export const accessChoiceReady = ({permissions, adminPermissions, organizers}: AssistantAccessChoice) =>
  permissions.length + adminPermissions.length > 0 && (permissions.length === 0 || organizers?.length !== 0);

export const accessFrom = ({permissions, adminPermissions, organizers}: AssistantAccessChoice): AssistantAccess => ({
  permissions, ...(adminPermissions.length ? {adminPermissions} : {}),
  ...(organizers && permissions.length ? {organizerIds: organizers.map((organizer) => organizer.organizerId)} : {}),
});

/** The only hosts an assistant may work on: the chosen ones, and a search to add more. */
function OrganizerPicker({chosen, onChanged}: {chosen: AssistantOrganizer[]; onChanged: (next: AssistantOrganizer[]) => void}) {
  const {organizers, query, setQuery} = useAssistantOrganizerSearch();
  const found = (organizers.data ?? []).filter((row) => !chosen.some((entry) => entry.organizerId === row.organizerId));
  return (
    <CatchStack gap={12}>
      {chosen.map((organizer) => (
        <CatchIndexRow key={organizer.organizerId} title={organizer.name} titleVariant="body-small" subtitle={organizer.city ?? undefined}
          action={{label: "Remove", onPressed: () => onChanged(chosen.filter((entry) => entry !== organizer))}} />
      ))}
      {chosen.length < 30 ? <CatchField recipe="input" title="Search hosts" value={query} onChanged={setQuery}
        inputHint="Host name" helperText="Up to 30 hosts" /> : null}
      {organizers.isError ? <CatchText as="p" variant="body-small" tone="secondary">Hosts couldn't be loaded. Try the search again.</CatchText> : null}
      {organizers.data && !found.length ? <CatchText as="p" variant="body-small" tone="secondary">No other hosts in Sales match.</CatchText> : null}
      {chosen.length < 30 ? found.slice(0, 5).map((organizer) => (
        <CatchIndexRow key={organizer.organizerId} title={organizer.name} titleVariant="body-small" subtitle={organizer.city ?? undefined}
          action={{label: "Add", onPressed: () => {
            onChanged([...chosen, organizer]);
            setQuery("");
          }}} />
      )) : null}
    </CatchStack>
  );
}

/** Which hosts the Sales permissions reach. Only someone who works on every host can narrow it. */
function HostsScope({value, onChanged}: {value: AssistantAccessChoice; onChanged: (next: AssistantAccessChoice) => void}) {
  const {organizers} = value;
  return organizers === null ? (
    <CatchIndexRow title="Works on every host in Sales" titleVariant="body-small" subtitle="Including the ones it adds"
      action={{label: "Limit to some", onPressed: () => onChanged({...value, organizers: []})}} />
  ) : <>
    <CatchIndexRow title="Works only on the hosts below" titleVariant="body-small" subtitle="It can't find or add any others"
      action={{label: "Cover every host", onPressed: () => onChanged({...value, organizers: null})}} />
    <OrganizerPicker chosen={organizers} onChanged={(next) => onChanged({...value, organizers: next})} />
  </>;
}

const toggled = <T extends string>(ticked: readonly T[], id: T, on: boolean): T[] =>
  on ? [...ticked, id] : ticked.filter((entry) => entry !== id);

/** What an assistant may do, area by area. It lists only what a person with these roles can do themselves. */
export function AssistantAccessWorkspace({roles, value, onChanged}: {
  roles: readonly string[]; value: AssistantAccessChoice; onChanged: (next: AssistantAccessChoice) => void;
}) {
  return (
    <CatchStack gap={24}>
      <CatchText as="p" variant="body-small" tone="secondary">
        Tick only what this assistant's job needs, and connect another one for a different job. Its access lasts 90 days.
        After that it stops working until it gets access again.
      </CatchText>
      {assistantAreasFor(roles).map((area) => (
        <CatchStack key={area.id} gap={12}>
          <CatchText as="h3" variant="body-small">{area.title}</CatchText>
          {area.sales.map(({id, label, description}) => (
            <CatchCheckboxInput key={id} label={label} description={description} value={value.permissions.includes(id)}
              onChanged={(on) => onChanged({...value, permissions: toggled(value.permissions, id, on)})} />
          ))}
          {area.sales.length && value.permissions.length && isOwnerOrAdmin(roles) ? <HostsScope value={value} onChanged={onChanged} /> : null}
          {area.permissions.map(({id, title, description}) => (
            <CatchCheckboxInput key={id} label={title} description={description} value={value.adminPermissions.includes(id)}
              onChanged={(on) => onChanged({...value, adminPermissions: toggled(value.adminPermissions, id, on)})} />
          ))}
        </CatchStack>
      ))}
    </CatchStack>
  );
}
