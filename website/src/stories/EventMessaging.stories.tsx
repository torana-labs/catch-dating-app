import {EventMessageWithdrawalCard} from "../features/eventMessaging/EventMessageWithdrawalPanel";
import {EventAssistanceView} from "../features/eventAssistance/EventAssistancePage";
import {eventWhatsappMessagingCopy as copy} from "../content/eventMessaging";
import {useState} from "react";
import type {Meta, StoryObj} from "@storybook/react-vite";

const meta = {title: "Marketing Website/Event message withdrawal",
  parameters: {catchComponentRegistry: {path: "design/website/components.json"}},
} satisfies Meta;
export default meta;
type Story = StoryObj<typeof meta>;

export const MessageWithdrawal: Story = {
  parameters: {catchComponent: {id: "event_message_withdrawal_card",
    routeIds: ["event_assistance"], states: ["enabled", "disabled", "uncertain", "error", "loading", "closed-instructions"]}},
  render: () => <WithdrawalPreview />,
};
export const MessageWithdrawalSaved: Story = {render: () => <WithdrawalPreview preference="disabled" />};
export const MessageWithdrawalUncertain: Story = {render: () => <WithdrawalPreview uncertain />};
export const MessageWithdrawalError: Story = {render: () => <WithdrawalPreview kind="error" />};
export const MessageWithdrawalLoading: Story = {render: () => <WithdrawalPreview kind="loading" />};

function WithdrawalPreview({preference = "enabled", uncertain = false, kind = "ready"}: {
  preference?: "enabled" | "disabled"; uncertain?: boolean; kind?: "ready" | "error" | "loading";
}) {
  const [saved, setSaved] = useState(false);
  const card = <EventMessageWithdrawalCard state={kind !== "ready" ? {kind} : {kind,
    view: {preference: saved ? "disabled" : preference, revision: 1, serverTime: 1000, expiresAt: 100_000},
    pending: false, uncertain: uncertain && !saved, notice: uncertain && !saved ? copy.uncertain : ""}}
    withdraw={() => setSaved(true)} refresh={() => undefined} />;
  return <EventAssistanceView screen={{kind: "unavailable", reason: "eventClosed"}}
    refreshing={false} refresh={() => undefined} submit={() => undefined} textPreferences={card} />;
}
