import {sha256} from "./oauth";

// Which app an agent is, and whether staff stopped it for every organizer.
// Agents register themselves anew for each connection, so a registration
// can't be blocked for good. What stays the same is where the app sends
// people back to: its website, or its own address scheme. An app that runs on
// a person's computer has neither, so it is known only by the name it gives
// itself, which it could change; blocking one is a speed bump.

export const AGENT_APP_BLOCKS = "agentAppBlocks";

/** Where the organizer door keeps its sign-ins (commands/agentDoor). */
export const AGENT_DOOR_COLLECTIONS = {clients: "agentOAuthClients",
  requests: "agentOAuthRequests", grants: "agentOAuthGrants",
  budgets: "agentDoorBudgets"} as const;

const LOOPBACK = ["localhost", "127.0.0.1", "[::1]"];

/** The apps a registration belongs to, the most telling address first. */
export function agentAppKeys(client: FirebaseFirestore.DocumentData):
  string[] {
  const uris = Array.isArray(client.redirectUris) ? client.redirectUris : [];
  const keys = uris.map((uri: unknown) => {
    const url = new URL(String(uri));
    if (url.protocol === "https:" && !LOOPBACK.includes(url.hostname)) {
      return `https://${url.hostname.replace(/\.$/u, "")}`;
    }
    if (["https:", "http:"].includes(url.protocol)) {
      return `localhost ${appName(client).toLowerCase()}`;
    }
    return `${url.protocol}//`;
  });
  const order = (key: string) => key.startsWith("https://") ? 0 :
    key.startsWith("localhost ") ? 2 : 1;
  return [...new Set(keys)].sort((a, b) =>
    order(a) - order(b) || a.localeCompare(b));
}

/** What the app calls itself, on one line. */
export function appName(client: FirebaseFirestore.DocumentData | undefined):
  string {
  return String(client?.clientName ?? "").replace(/[\s\p{C}]+/gu, " ").trim() ||
    "Unnamed agent";
}

export const blockRef = (db: FirebaseFirestore.Firestore, appKey: string) =>
  db.collection(AGENT_APP_BLOCKS).doc(sha256(appKey));

/** Whether any app this registration belongs to is blocked. */
export async function agentAppBlocked(db: FirebaseFirestore.Firestore,
  client: FirebaseFirestore.DocumentData): Promise<boolean> {
  const blocks = await Promise.all(agentAppKeys(client)
    .map((key) => blockRef(db, key).get()));
  return blocks.some((block) => block.exists);
}
