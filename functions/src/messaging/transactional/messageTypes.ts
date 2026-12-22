import {hostMembershipRenewalReminderMessage} from
  "../hostMembershipRenewals/renewalReminderMessage";
import {guestPaymentReceiptMessage} from
  "../guestReceipts/guestReceiptMessage";
import type {MessageType} from "./model";
import type {MessageTypeDefinition} from "./registry";

/** Every message type the bridge sends, by name. */
export const messageTypes: Readonly<Record<MessageType,
  MessageTypeDefinition>> = Object.freeze({
    guestPaymentReceipt: guestPaymentReceiptMessage,
    hostMembershipRenewalReminder: hostMembershipRenewalReminderMessage,
  });
