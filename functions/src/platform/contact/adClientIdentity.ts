import type {CallableRequest} from "firebase-functions/v2/https";

const ipPattern = /^[0-9A-Fa-f:.]{2,64}$/u;

// eslint-disable-next-line no-control-regex
const userAgentPattern = /^[^\u0000-\u001f\u007f]{1,512}$/u;

/** The caller's network identity as the callable saw it. */
export interface AdClientIdentity {
  clientIpAddress: string | null;
  clientUserAgent: string | null;
}

/** Reads IP and user agent from the callable request; malformed values are
 * dropped rather than stored. The first x-forwarded-for hop is the client. */
export function adClientIdentity(
  request: Pick<CallableRequest<unknown>, "rawRequest">,
): AdClientIdentity {
  const raw = request.rawRequest;
  const forwarded = raw?.get?.("x-forwarded-for")?.split(",")[0]?.trim();
  const ip = forwarded || raw?.ip || null;
  const agent = raw?.get?.("user-agent")?.trim() || null;
  return {
    clientIpAddress: ip && ipPattern.test(ip) ? ip : null,
    clientUserAgent: agent && userAgentPattern.test(agent) ? agent : null,
  };
}
