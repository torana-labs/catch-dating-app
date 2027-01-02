import {
  CatchButton,
  CatchField,
  CatchStack,
  CatchText,
  CatchWorkspaceHeader,
  CatchAdminLoadBoundary,
} from "@catch/web-ui";
import {useState} from "react";
import type {MessagingChannel} from "../api/messagingStopsRepository";
import type {MessagingStopsController} from
  "../controllers/useMessagingStopsController";

const CHANNELS: readonly {id: MessagingChannel; title: string;
  body: string}[] = [
  {id: "app", title: "App notifications",
    body: "Chats, event changes and news still show inside the app."},
  {id: "whatsapp", title: "WhatsApp",
    body: "From our number and from organizers' own numbers."},
  {id: "sms", title: "Text messages",
    body: "Sign-in codes are not affected."},
  {id: "rcs", title: "RCS", body: "Event-day messages in the US."},
  {id: "email", title: "Email",
    body: "Receipts, bills, approvals and our own alerts."},
];

/**
 * Settings → Messages: a switch per channel. Off stops every message on that
 * channel, weddings included.
 */
export function MessagingStopsWorkspace({settings}: {
  settings: MessagingStopsController;
}) {
  const [draft, setDraft] = useState<MessagingChannel[] | null>(null);
  const saved = settings.stops;
  const stopped = draft ?? saved?.channels ?? [];
  const changed = draft !== null && saved !== null &&
    (draft.length !== saved.channels.length ||
      draft.some((channel) => !saved.channels.includes(channel)));
  const toggle = (channel: MessagingChannel, sending: boolean) =>
    setDraft(sending ? stopped.filter((item) => item !== channel) :
      [...stopped, channel]);
  return (
    <>
      <CatchWorkspaceHeader
        actions={saved && settings.canEdit ? (
          <CatchButton
            label={settings.isSaving ? "Saving" : "Save"}
            onPressed={changed && !settings.isSaving ? async () => {
              if (await settings.save(stopped)) setDraft(null);
            } : null}
            size="sm"
          />
        ) : undefined}
        kicker="Settings"
        note={settings.canEdit ? undefined :
          "Only the owner or an admin changes these"}
        title="Messages"
      />
      {!saved ? (
        <CatchAdminLoadBoundary onRetry={settings.refresh} state={settings.loadState === "error" ? "error" : "loading"} what="message channels">{null}</CatchAdminLoadBoundary>
      ) : (
        <CatchStack gap={12}>
          <CatchText as="p" tone="secondary" variant="body-small">
            Switch a channel off to stop every message on it, for every
            organizer and every wedding. Campaigns, approvals, bills and
            event-day messages wait and go out when you switch it back on, if
            they are not out of date by then. App notifications are not sent later, and replies people type are refused until then.
          </CatchText>
          {CHANNELS.map(({id, title, body}) => (
            <CatchField
              body={body}
              key={id}
              onChanged={settings.canEdit ?
                (sending: boolean) => toggle(id, sending) : null}
              recipe="toggle"
              title={title}
              value={!stopped.includes(id)}
            />
          ))}
        </CatchStack>
      )}
    </>
  );
}
