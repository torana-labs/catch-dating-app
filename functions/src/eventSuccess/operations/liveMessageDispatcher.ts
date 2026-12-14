import type {Firestore} from "firebase-admin/firestore";
import {MetaWhatsappProvider} from
  "../../platform/delivery/organizerWhatsappProvider";
import {GuestAssistanceStore} from "./guestAssistanceStore";
import {GuestLinkKeyStore} from "../../platform/guestLinkKeyStore";
import type {GuestLinkSigningKeys} from
  "../../platform/guestLinkSigningKeys";
import {threadIdentity} from "./guestRecords";
import {hasAutomaticDelivery} from "./deliveryWorkRecords";
import type {MessageRecord} from "./messageOutbox";
import {EventMessageWorker} from "./messageWorker";
import {EventWhatsappWorker} from "./whatsappWorker";
import {WhatsappDispatchStore} from "./whatsappDispatchStore";

interface ChannelDependencies {
  whatsappEnabled: () => boolean;
}
const channelDefaults: ChannelDependencies = {
  whatsappEnabled: () => process.env.META_WHATSAPP_ENABLED === "true",
};

/** Stable per-message grant across retries, workers and fallback channels. */
export const deliveryGrantOperation = (messageId: string) =>
  "delivery:" + messageId;

type WorkerFactory = (message: MessageRecord, keys: GuestLinkSigningKeys) =>
  Pick<EventMessageWorker, "dispatch">;

export class LiveMessageDispatcher {
  constructor(private readonly db: Firestore,
    private readonly clock: () => number = Date.now,
    private readonly keyStore: Pick<GuestLinkKeyStore, "access"> =
    new GuestLinkKeyStore(),
    private readonly factory?: WorkerFactory) {}

  async dispatch(message: MessageRecord, deadline: number) {
    if (!hasAutomaticDelivery(message)) {
      throw new Error("Automatic delivery authority unavailable");
    }
    const keys = await this.keyStore.access();
    if (this.clock() >= deadline) throw new Error("Delivery execution expired");
    const link = await new GuestAssistanceStore(this.db, this.clock).issueLink(
      threadIdentity(message.intent), deliveryGrantOperation(message.messageId),
      keys);
    // The secret only passes through the signing/rendering boundary in memory.
    const worker = this.factory ? this.factory(message, keys) :
      createLiveMessageWorker(this.db, message, keys, this.clock);
    if (this.clock() >= deadline) throw new Error("Delivery execution expired");
    return worker.dispatch(message.messageId, link.linkId, deadline);
  }
}

/** Shared production composition; provider enablement grants no send. */
export function createLiveMessageWorker(db: Firestore, message: MessageRecord,
  keys: GuestLinkSigningKeys, clock: () => number = Date.now,
  deps: ChannelDependencies = channelDefaults) {
  const automation = message.intent.automation;
  if (!automation || (message.intent.kind === "joiningUpdate" &&
      !message.intent.automation?.runtimeBinding)) {
    throw new Error("Automatic sender selection unavailable");
  }
  const workers: ConstructorParameters<typeof EventMessageWorker>[1] = {};
  for (const route of automation.routes) {
    if (route.routeId === "organizerEventWhatsapp" &&
          deps.whatsappEnabled()) {
      // Template sends use the organizer's bound token. App credentials are
      // needed by onboarding, not by this restricted sendTemplate port.
      const provider = new MetaWhatsappProvider({appId: "", appSecret: "",
        configId: "", graphVersion:
            process.env.META_WHATSAPP_GRAPH_VERSION ?? "v23.0"},
      fetch, clock);
      workers.whatsapp = new EventWhatsappWorker(new WhatsappDispatchStore(
        db, route.senderId, keys, clock), provider, undefined,
      clock);
    }
  }
  return new EventMessageWorker(db, workers, clock);
}
