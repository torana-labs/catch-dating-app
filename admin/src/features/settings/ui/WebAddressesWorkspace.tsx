import {
  CatchButton, CatchDialog, CatchEmptyState, CatchField, CatchIndexRow, CatchStack, CatchText, CatchWorkspaceHeader,
} from "@catch/web-ui";
import {useState} from "react";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {WebAddress, WebAddressAction} from "../api/webAddressesRepository";
import type {WebAddressesController} from "../controllers/useWebAddressesController";

const noteLimit = 500;

const statusLabels: Record<WebAddress["status"], string> = {
  pendingDns: "Waiting for the owner's records",
  verified: "Records found",
  provisioning: "Getting its certificate",
  active: "Live",
  lapsed: "Stopped, records missing",
  suspended: "Suspended",
  failed: "Failed, owner can retry",
  expired: "Expired",
  removed: "Removed",
};

const isHeld = (address: WebAddress) => address.reviewState === "held" && address.status !== "suspended";

const statusOf = (address: WebAddress) => isHeld(address) ? "Needs your check" : statusLabels[address.status];

function toneOf(address: WebAddress) {
  if (address.status === "suspended" || address.status === "failed") return "danger" as const;
  if (isHeld(address) || address.status === "lapsed") return "warning" as const;
  return address.status === "active" ? "success" as const : undefined;
}

const bodyOf = (address: WebAddress) => address.suspensionReason ??
  (isHeld(address) ? address.reviewReason ?? undefined : address.providerErrors[0]);

const dayOf = (millis: number) => shortDateLabel(new Date(millis).toISOString());

const datesOf = (address: WebAddress) => address.activatedAtMillis === null ?
  `Asked for ${dayOf(address.reservedAtMillis)}` : `Live since ${dayOf(address.activatedAtMillis)}`;

const questions: Record<WebAddressAction, {title: string; message: string; confirm: string; notice: string}> = {
  approve: {title: "Approve", confirm: "Approve", notice: "Approved.",
    message: "The organizer's page can go live there once their records are in place."},
  suspend: {title: "Suspend", confirm: "Suspend", notice: "Suspended. The address stops within a minute.",
    message: "The address stops showing the organizer's page. Their page on our own site stays up. The owner sees that it is paused, not your reason."},
  unsuspend: {title: "Bring back", confirm: "Bring back", notice: "The address is back.",
    message: "The address picks up where it was before it was suspended."},
};

/** Organizers' own web addresses: checking the ones that were held, and stopping one that is misused. */
export function WebAddressesWorkspace({controller}: {controller: WebAddressesController}) {
  const {addresses, decide, isSaving} = controller;
  // The address stays named while its dialog closes.
  const [asking, setAsking] = useState<{address: WebAddress; action: WebAddressAction; open: boolean} | null>(null);
  const [note, setNote] = useState("");
  const question = asking ? questions[asking.action] : null;
  const needsNote = asking !== null && asking.action !== "approve";
  const trimmed = note.trim();
  const close = () => {
    setNote("");
    setAsking((current) => current && {...current, open: false});
  };
  const ask = (address: WebAddress, action: WebAddressAction) => {
    setNote("");
    setAsking({address, action, open: true});
  };
  const confirm = () => {
    if (!asking || !question) return;
    close();
    void decide({action: asking.action, hostname: asking.address.hostname, generation: asking.address.generation,
      note: needsNote ? trimmed : null}, question.notice);
  };
  const action = (address: WebAddress, kind: WebAddressAction) => (
    <CatchButton key={kind} label={questions[kind].title} semanticsLabel={`${questions[kind].title} ${address.hostname}`}
      size="sm" variant="secondary" onPressed={isSaving ? null : () => ask(address, kind)} />
  );
  const domains = addresses.data?.domains ?? [];
  return (
    <>
      <CatchWorkspaceHeader kicker="Settings" title="Web addresses" />
      <CatchStack gap={12}>
        <CatchText as="p" variant="body-small" tone="secondary">
          Addresses organizers use for their own page. One that looks like another brand, or asks for logins or payments, waits here for your check.
        </CatchText>
        {addresses.isPending ? <CatchText as="p" variant="body-small" tone="secondary">Loading addresses…</CatchText> : null}
        {addresses.isError ? (
          <CatchEmptyState title="Addresses couldn't be loaded" message="Check your connection and try again."
            actions={<CatchButton label="Try again" variant="secondary" onPressed={() => void addresses.refetch()} />} />
        ) : null}
        {addresses.isSuccess && domains.length === 0 ? (
          <CatchText as="p" variant="body-small" tone="secondary">No organizer has added an address.</CatchText>
        ) : null}
        {domains.length ? <CatchStack gap={0}>{domains.map((address) => (
          <CatchIndexRow key={address.hostname} density="regular" title={address.hostname} wrap
            subtitle={address.organizerName ?? "Organizer no longer listed"} status={statusOf(address)} statusTone={toneOf(address)}
            body={bodyOf(address)} meta={datesOf(address)}
            footer={<CatchStack direction="row" gap={8}>
              {isHeld(address) ? action(address, "approve") : null}
              {action(address, address.status === "suspended" ? "unsuspend" : "suspend")}
            </CatchStack>} />
        ))}</CatchStack> : null}
      </CatchStack>
      <CatchDialog open={asking?.open ?? false} onClose={close}
        title={`${question?.title ?? "Change"} ${asking?.address.hostname ?? "this address"}?`} message={question?.message ?? ""}
        cancel={{label: "Cancel", onPressed: close}}
        confirm={{label: question?.confirm ?? "Save", ...(asking?.action === "suspend" ? {tone: "danger" as const} : {}),
          onPressed: isSaving || (needsNote && (!trimmed || trimmed.length > noteLimit)) ? null : confirm}}>
        {needsNote ? <CatchField maxLines={3} recipe="input" title="Why" value={note} onChanged={setNote}
          errorText={trimmed.length > noteLimit ? `Keep it under ${noteLimit} characters.` : null} /> : null}
      </CatchDialog>
    </>
  );
}
