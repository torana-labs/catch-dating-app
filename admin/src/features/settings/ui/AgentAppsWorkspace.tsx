import {
  CatchButton, CatchDialog, CatchEmptyState, CatchField, CatchIndexRow, CatchSection, CatchStack, CatchText,
} from "@catch/web-ui";
import {useState} from "react";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {AgentApp} from "../api/agentAppsRepository";
import type {AgentAppsController} from "../controllers/useAgentAppsController";

const reasonLimit = 500;
const localPrefix = "localhost ";
const isLocal = ({appKey}: AgentApp) => appKey.startsWith(localPrefix);
const count = (value: number, one: string) => `${value} ${value === 1 ? one : `${one}s`}`;

/** What an app calls itself, or its address when nobody has it connected. */
const nameOf = (app: AgentApp) => app.names.join(", ") ||
  (isLocal(app) ? app.appKey.slice(localPrefix.length) : app.appKey);

/** Where the app sends people back to: the only part of it that is known for sure. */
const addressOf = (app: AgentApp) => isLocal(app) ? "Runs on the person's own computer" :
  app.appKey.startsWith("https://") ? app.appKey.slice("https://".length) : `App that opens ${app.appKey} links`;

const usageOf = (app: AgentApp) => app.connections === 0 ? "Not connected to any organizer" :
  `${count(app.connections, "connection")} at ${count(app.organizers, "organizer")} · Last active ${shortDateLabel(app.lastActiveAt)}`;

/** The apps organizers connected their own agents with, and blocking one for everybody. */
export function AgentAppsWorkspace({controller}: {controller: AgentAppsController}) {
  const {apps, setBlock, isSaving} = controller;
  // The app stays named while its dialog closes.
  const [asking, setAsking] = useState<{app: AgentApp; open: boolean} | null>(null);
  const [reason, setReason] = useState("");
  const blocking = asking !== null && asking.app.block === null;
  const trimmed = reason.trim();
  const close = () => setAsking((current) => current && {...current, open: false});
  const ask = (app: AgentApp) => {
    setReason("");
    setAsking({app, open: true});
  };
  const confirm = () => {
    if (!asking) return;
    close();
    void setBlock({appKey: asking.app.appKey, ...(blocking ? {blocked: true, reason: trimmed} : {blocked: false})});
  };
  return (
    <>
      <CatchSection title="Organizers' agents">
        <CatchStack gap={12}>
          <CatchText as="p" variant="body-small" tone="secondary">
            Apps organizers connected to their own accounts. Blocking one stops it for every organizer. This list shows counts, not what an agent did.
          </CatchText>
          {apps.isPending ? <CatchText as="p" variant="body-small" tone="secondary">Loading apps…</CatchText> : null}
          {apps.isError ? (
            <CatchEmptyState title="Apps couldn't be loaded" message="Check your connection and try again."
              actions={<CatchButton label="Try again" variant="secondary" onPressed={() => void apps.refetch()} />} />
          ) : null}
          {apps.data?.apps.length === 0 ? (
            <CatchText as="p" variant="body-small" tone="secondary">No organizer has connected an agent.</CatchText>
          ) : null}
          {apps.data?.apps.length ? <CatchStack gap={0}>{apps.data.apps.map((app) => (
            <CatchIndexRow key={app.appKey} density="regular" title={nameOf(app)} subtitle={addressOf(app)} wrap
              status={app.block ? `Blocked ${shortDateLabel(app.block.blockedAt)}` : undefined} statusTone={app.block ? "danger" : undefined}
              body={app.block?.reason} meta={usageOf(app)}
              footer={<CatchButton label={app.block ? "Unblock" : "Block"} semanticsLabel={`${app.block ? "Unblock" : "Block"} ${nameOf(app)}`}
                size="sm" variant="secondary" onPressed={isSaving ? null : () => ask(app)} />} />
          ))}</CatchStack> : null}
          {apps.data?.truncated ? <CatchText as="p" variant="body-small" tone="secondary">
            More agents are connected than this list counts, so the numbers are too low.
          </CatchText> : null}
        </CatchStack>
      </CatchSection>
      <CatchDialog open={asking?.open ?? false} onClose={close}
        title={`${blocking ? "Block" : "Unblock"} ${asking ? nameOf(asking.app) : "this app"}?`}
        message={!blocking ? "Organizers can connect it again. Connections that haven't expired start working again." :
          "It stops at once for every organizer, and nobody can connect it. Their connections come back if you unblock it." +
          (asking && isLocal(asking.app) ? " It is known only by the name it gives itself, so it could return under another one." : "")}
        cancel={{label: "Cancel", onPressed: close}}
        confirm={blocking ? {label: "Block", tone: "danger",
          onPressed: isSaving || !trimmed || trimmed.length > reasonLimit ? null : confirm} :
          {label: "Unblock", onPressed: isSaving ? null : confirm}}>
        {blocking ? <CatchField maxLines={3} recipe="input" title="Why" value={reason} onChanged={setReason}
          errorText={trimmed.length > reasonLimit ? `Keep it under ${reasonLimit} characters.` : null} /> : null}
      </CatchDialog>
    </>
  );
}
