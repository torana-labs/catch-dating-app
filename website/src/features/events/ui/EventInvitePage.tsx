import {CatchButton, CatchIndexRow, CatchSection, CatchSkeleton, CatchStack} from "@catch/web-ui";
import {interpolateContent as fill} from "@content/interpolate";
import {useEffect, useState} from "react";
import {useParams} from "react-router";
import {eventInviteCopy as copy} from "../../../content/eventInvite";
import {type EventInviteLanding, resolveEventInviteLanding} from "../../../shared/firebase/firebase";
import {eventInviteSessionId, eventInviteToken} from "../../../shared/eventInviteAttribution";
import {EventBookingFrame} from "../../../shared/site/EventBookingFrame";

const noop = () => undefined;

function replaceLocation(url: string) {
  window.location.replace(url);
}

/**
 * Where an invitation goes. A Catch event's invitation opens its event page
 * with the token after `#`, where only the browser sees it; that page records
 * the open and carries the invitation into registration. An event-mode invitation goes to the
 * destination the server issued for it, and so does an external one once the guest has read where it goes.
 */
export function inviteDestination(landing: EventInviteLanding, inviteToken: string): string | null {
  if (landing.destinationKind !== "catchEvent") return landing.destinationUrl;
  return `/events/${encodeURIComponent(landing.eventId)}/#i=${encodeURIComponent(inviteToken)}`;
}

/** A shared site link's token, which `/go/` opens and counts. Invitations' own tokens are longer. */
const siteLinkToken = /^[A-Za-z0-9]{12}$/u;

const when = (millis: number) => new Intl.DateTimeFormat("en-IN", {weekday: "short", day: "numeric", month: "short",
  hour: "numeric", minute: "2-digit"}).format(millis);

/**
 * An event booked on another site: what it is, that the booking is finished
 * and kept there, and the way on. A jump with no word reads as a scam, and
 * guests later look for the booking in the wrong place.
 */
export function InviteElsewhere({landing, url}: {landing: EventInviteLanding; url: string}) {
  const source = landing.sourceLabel;
  return (
    <EventBookingFrame body={fill(copy.elsewhereBody, {source})} kicker={copy.kicker} title={landing.title}>
      <CatchStack gap={20}>
        <CatchSection container="tile" dividers="between">
          <CatchIndexRow density="compact" title={copy.elsewhereWhen} value={when(landing.startTimeMillis)} />
          <CatchIndexRow density="compact" title={copy.elsewhereWhere} value={landing.locationName} />
        </CatchSection>
        <CatchButton fullWidth href={url} label={fill(copy.elsewhereAction, {source})} onPressed={noop} trailingIcon="openExternal" />
      </CatchStack>
    </EventBookingFrame>
  );
}

/** What the page shows: the invitation loading, a link that cannot open, or a check that did not finish. */
type InviteScreen = "loading" | "unavailable" | "unreachable";

/** The server's answers for a link that is malformed, unknown, withdrawn, ended or incomplete. */
const unavailableCodes = new Set([
  "functions/not-found", "functions/invalid-argument", "functions/failed-precondition", "functions/permission-denied",
]);

/**
 * Sorts a failed resolve: the server turning the link down means it cannot
 * open; anything else (the network, a blocked App Check, a rate limit, a
 * build without Firebase) means the check did not finish and may be retried.
 */
function inviteFailureScreen(error: unknown): Exclude<InviteScreen, "loading"> {
  const code = error && typeof error === "object" && "code" in error ? String(error.code) : "";
  return unavailableCodes.has(code) ? "unavailable" : "unreachable";
}

/**
 * The invitation link (CAT-252). It resolves the opaque token, which also
 * records the open, and goes on to the event page, so booking happens in one
 * place. An event sold on another site shows a short step first. Otherwise
 * only a link that cannot resolve stays here: one the server turns
 * down says it is unavailable; one whose check did not finish offers a retry.
 */
export function EventInvitePage({resolve = resolveEventInviteLanding, redirect = replaceLocation}: {
  resolve?: typeof resolveEventInviteLanding;
  redirect?: (url: string) => void;
} = {}) {
  const {inviteToken: address = ""} = useParams<{inviteToken: string}>();
  // `/invite/link/` is where `/go/` sends an invitation whose event is hosted
  // elsewhere, with the token after `#`.
  const inviteToken = address === "link" ? eventInviteToken() ?? "" : address;
  const [screen, setScreen] = useState<InviteScreen>("loading");
  const [attempt, setAttempt] = useState(0);
  const [elsewhere, setElsewhere] = useState<{landing: EventInviteLanding; url: string} | null>(null);

  useEffect(() => {
    let active = true;
    setElsewhere(null);
    if (!inviteToken) {
      setScreen("unavailable");
      return;
    }
    if (siteLinkToken.test(address)) {
      redirect(`/go/${address}`);
      return;
    }
    setScreen("loading");
    void resolve({inviteToken, sessionId: eventInviteSessionId()}).then((landing) => {
      if (!active) return;
      const destination = inviteDestination(landing, inviteToken);
      if (destination && landing.destinationKind === "externalBooking") setElsewhere({landing, url: destination});
      else if (destination) redirect(destination);
      else setScreen("unavailable");
    }).catch((error: unknown) => {
      if (active) setScreen(inviteFailureScreen(error));
    });
    return () => {
      active = false;
    };
  }, [address, attempt, inviteToken, redirect, resolve]);

  if (elsewhere) return <InviteElsewhere {...elsewhere} />;
  // The LiveInvite board: an invitation that cannot resolve says why under its
  // headline and offers help; one on its way shows the invitation loading.
  if (screen === "unavailable") {
    return (
      <EventBookingFrame body={copy.unavailableBody} kicker={copy.brand} title={copy.unavailableTitle}>
        <CatchButton fullWidth href="/help/" label={copy.helpAction} onPressed={noop} variant="secondary" />
      </EventBookingFrame>
    );
  }
  if (screen === "unreachable") {
    return (
      <EventBookingFrame body={copy.unreachableBody} kicker={copy.brand} title={copy.unreachableTitle}>
        <CatchStack>
          <CatchButton fullWidth label={copy.retryAction} onPressed={() => setAttempt((count) => count + 1)} />
          <CatchButton fullWidth href="/help/" label={copy.helpAction} onPressed={noop} variant="secondary" />
        </CatchStack>
      </EventBookingFrame>
    );
  }
  return (
    <EventBookingFrame kicker={copy.kicker} title={copy.title}>
      <CatchSkeleton count={3} label={copy.loading} shape="rows" />
    </EventBookingFrame>
  );
}
