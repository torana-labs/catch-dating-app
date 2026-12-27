import {onRequest} from "firebase-functions/v2/https";
import {adminSession} from "../../../surfaces/admin/agentDoor/session";
import {ADMIN_AGENT_CALLABLES} from "../../admin/wiring/agentCallables";
import {listingSuppressionHmacKey} from
  "../../../platform/listingSuppressions/registry";
import {serveAssistants, type StaffTools} from "../../../domain/sales/salesAssistant/http";

const staffTools: StaffTools = ({db, now, getUser}) => (connection) =>
  adminSession({db, now, getUser, callables: ADMIN_AGENT_CALLABLES,
    ...connection}, connection.clientId);

// The Admin agent door keeps the name it had when Sales was its only area, so
// connected assistants keep working. Payment keys stay out of it: only a
// person's approval runs what needs them (entries/admin/wiring/assistantRequests.ts).
export const salesAssistant = onRequest({
  region: "asia-south1", invoker: "public", cors: false,
  // The slowest report Admin offers may take two minutes.
  maxInstances: 10, timeoutSeconds: 120, memory: "1GiB",
  // hosts.add and the outreach queue check the do-not-list.
  secrets: [listingSuppressionHmacKey],
}, (req, res) => serveAssistants(req, res, staffTools));
