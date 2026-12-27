import {ADMIN_AGENT_TOOLS, type AdminAgentTool} from
  "../../../platform/generated/adminActionCatalog";

// Which Admin permissions a role can hand to an assistant. The catalog says
// (contracts/admin); a delegation stores the ones that were approved.

/** Whether someone with these roles may use this tool. */
export const mayUse = (roles: readonly string[], tool: AdminAgentTool):
  boolean => tool.roles.some((role) => roles.includes(role));

/** The permissions someone with these roles could give an assistant. */
export function permissionsFor(roles: readonly string[]): Set<string> {
  return new Set(ADMIN_AGENT_TOOLS.filter((tool) => mayUse(roles, tool))
    .map((tool) => tool.permission));
}
