import {Timestamp} from "firebase-admin/firestore";
import {
  decideConnection, OAuthError, readPendingConnection, type OAuthDeps,
  type OAuthDoor,
} from "../../../../platform/agentAccess/oauth";
import {organizerPageOff} from "../../../../domain/organizers/pageStatus";
import {AGENT_SCOPES, type AgentScope} from
  "../../../../platform/generated/agentCommandTools";
import {BRAND} from "../../../../platform/generated/brand";
import type {OrganizerDocument} from
  "../../../../platform/generated/firestoreAdminTypes";
import {agentScopeAllowed} from
  "../../../../platform/access/organizerPermissions";
import {requireOrganizerManager} from "../../../../platform/access/organizerManagerAuthority";
import {AGENT_DOOR_COLLECTIONS, agentAppBlocked} from
  "../../../../platform/agentAccess/appBlocks";
import {readRecord} from
  "../../../../platform/records/checkedReads";
import {validateOrganizerDocument} from
  "../../../../platform/generated/validators/organizerDocument";

// The organizer agent door's OAuth settings and consent (README.md). The
// OAuth 2.1 server is shared with every agent door (platform/agentAccess).
// Here an approval binds the connection to one team member of one organizer
// and to the scopes that member ticked, which come from the command catalog.

export const AGENT_OAUTH_DOOR: OAuthDoor = {
  collections: AGENT_DOOR_COLLECTIONS,
  classification: "organizer_private",
  scopes: AGENT_SCOPES.map((scope) => scope.id),
  resourceName: BRAND.name,
  defaultOrigin: BRAND.web.origin,
  allowedHosts: () => agentDoorHosts(),
  consentPath: "/agents/connect",
  tokenPrefix: "oa",
  requestFields: {memberUid: null, organizerId: null, connectedAt: null},
  blocked: agentAppBlocked,
};

/** The hosts an issuer may be named for: the website's origins. */
export function agentDoorHosts(project = process.env.GCLOUD_PROJECT ?? ""):
  string[] {
  const hosts = [new URL(BRAND.web.origin).host,
    new URL(BRAND.web.wwwOrigin).host];
  if (project) hosts.push(`${project}.web.app`, `${project}.firebaseapp.com`);
  if (process.env.FUNCTIONS_EMULATOR === "true") {
    hosts.push("localhost:5000", "127.0.0.1:5000", "localhost:3000");
  }
  return hosts;
}

/** What a connection acts as once a team member approves it. */
export interface AgentSubject {
  memberUid: string;
  organizerId: string;
  /** The granted scopes, space-separated, in the catalog's order. */
  scope: string;
}

/** The subject an access token carries, or null when it isn't one. */
export function agentSubject(subject: Record<string, unknown>):
  AgentSubject | null {
  const {memberUid, organizerId, scope} = subject;
  return typeof memberUid === "string" && memberUid !== "" &&
    typeof organizerId === "string" && organizerId !== "" &&
    typeof scope === "string" ? {memberUid, organizerId, scope} : null;
}

export interface AgentConnectionView {
  requestId: string;
  clientName: string;
  redirectHost: string;
  expiresAt: string;
  /** Every scope the agent asked for, as the consent screen shows it. */
  scopes: AgentScope[];
}

/** What a team member sees before approving: the agent and its scopes. */
export async function readAgentConnection(deps: OAuthDeps,
  requestId: string): Promise<AgentConnectionView> {
  const pending = await readPendingConnection(deps, AGENT_OAUTH_DOOR,
    requestId);
  return {requestId: pending.requestId, clientName: pending.clientName,
    redirectHost: pending.redirectHost, expiresAt: pending.expiresAt,
    scopes: AGENT_SCOPES.filter((scope) => pending.scopes.includes(scope.id))
      .map((scope) => ({...scope}))};
}

/** The ticked scopes as a grant stores them; the member must hold each. */
export function grantableScope(ticked: ReadonlySet<string>,
  organizer: OrganizerDocument, memberUid: string): string {
  const beyond = [...ticked].filter((scope) =>
    !agentScopeAllowed(organizer, memberUid, scope));
  if (beyond.length) {
    throw new OAuthError(400, "invalid_scope",
      "You can only let an agent do what the owner lets you and your " +
      "agents do.");
  }
  return AGENT_OAUTH_DOOR.scopes.filter((scope) => ticked.has(scope))
    .join(" ");
}

/**
 * A team member's answer. Approval names the organizer the agent works for
 * (one the member manages, checked in the decision's transaction) and the
 * scopes ticked, which must be some of those the agent asked for.
 */
export async function decideAgentConnection(deps: OAuthDeps,
  memberUid: string, input: {requestId: string; decision: "approve" | "deny";
    organizerId?: string; scopes?: string[]}): Promise<{redirectUrl: string}> {
  if (input.decision === "deny") {
    return decideConnection(deps, AGENT_OAUTH_DOOR, memberUid,
      {requestId: input.requestId, decision: "deny"});
  }
  const organizerId = input.organizerId;
  const ticked = new Set(input.scopes ?? []);
  if (!organizerId) {
    throw new OAuthError(400, "invalid_request",
      "Choose the organizer this agent works for.");
  }
  if (ticked.size === 0) {
    throw new OAuthError(400, "invalid_request",
      "Tick at least one thing this agent may do.");
  }
  return decideConnection(deps, AGENT_OAUTH_DOOR, memberUid, {
    requestId: input.requestId, decision: "approve",
    subject: async (tx, request) => {
      const asked = new Set(String(request.scope).split(" "));
      if ([...ticked].some((scope) => !asked.has(scope))) {
        throw new OAuthError(400, "invalid_scope",
          "Grant only what this agent asked for.");
      }
      await requireOrganizerManager({db: deps.db, organizerId,
        actorUid: memberUid, need: "member", transaction: tx});
      const organizer = await tx.get(
        deps.db.collection("organizers").doc(organizerId));
      if (organizerPageOff(organizer.data())) {
        throw new OAuthError(403, "access_denied",
          "This organizer is suspended, so agents can't use it.");
      }
      const subject: AgentSubject = {memberUid, organizerId,
        scope: grantableScope(ticked, readRecord(organizer,
          validateOrganizerDocument),
        memberUid)};
      return {...subject, connectedAt: Timestamp.fromDate(deps.now())};
    },
  });
}
