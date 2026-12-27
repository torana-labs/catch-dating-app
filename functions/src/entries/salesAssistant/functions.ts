// The Functions this area deploys. src/index.ts re-exports this file
// (read by functions/scripts/functionExports.cjs).

export {
  salesAssistant,
} from "./wiring/http";
export {
  adminDecideAssistantConnection, adminGetAssistantConnection,
  adminListAssistantConnections, adminUpdateAssistantConnection,
} from "../../surfaces/admin/salesAssistant/connectionCallables";
