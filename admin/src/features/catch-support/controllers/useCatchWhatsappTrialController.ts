import {useMutation} from "@tanstack/react-query";
import {useEffect, useMemo, useRef, useState} from "react";
import {useAdminPendingOperationGuard} from "../../../shared/pendingOperation";
import {CatchWhatsappReplyAttempts, CatchWhatsappReplySession} from
  "../../../shared/controllers/catchWhatsappReplySession";
import {catchWhatsappTrialApi, type CatchTrialApi, type CatchTrialScope} from
  "../api/catchWhatsappTrialRepository";

// Page-lifetime tombstones live outside the session-keyed provider subtree.
// Retain only project + opaque inbound ID across account changes/remounts, never
// review text, reply text, tokens, actor IDs or results. No browser persistence;
// server claims remain authoritative across reloads and other tabs/devices.
const replyAttempts = new CatchWhatsappReplyAttempts();

type TrialContext = NonNullable<
  Parameters<CatchWhatsappReplySession["setContext"]>[0]>;

/**
 * One staff session's trial: its reply session and what the page shows around
 * it. It changes in place, so a reply that lands late finds its own trial
 * closed instead of writing into the next one.
 */
class CatchTrial {
  readonly session = new CatchWhatsappReplySession(replyAttempts);
  active = true;
  busy = false;
  error = "";
  eventId = "";

  constructor(private readonly context: TrialContext) {
    this.session.setContext(context);
  }

  open() {
    this.active = true;
    // StrictMode may retire and restore this trial without another render.
    this.session.setContext(this.context);
  }

  close() {
    this.active = false;
    this.session.setContext(null);
    this.eventId = "";
    this.error = "";
  }

  start() {
    this.busy = true;
    this.error = "";
  }

  finish() {
    this.busy = false;
  }

  say(error: string) {
    this.error = error;
  }

  /** Changing the target invalidates any visible review and confirmation. */
  target(eventId: string) {
    this.eventId = eventId;
    this.session.setContext(null);
    this.session.setContext(this.context);
    this.error = "";
  }
}

export function useCatchWhatsappTrialController({scope, enabled,
  api = catchWhatsappTrialApi}: {
  scope: CatchTrialScope; enabled: boolean; api?: CatchTrialApi;
}) {
  const {beginOperation, endOperation} = useAdminPendingOperationGuard();
  const trial = useMemo(() => new CatchTrial({actorUid: scope.actorUid,
    projectId: scope.projectId, sessionKey: scope.sessionKey, enabled}),
  [scope.actorUid, scope.projectId, scope.sessionKey, enabled]);
  const latest = useRef({trial, scope});
  latest.current = {trial, scope};
  const [, render] = useState(0);
  const refresh = () => render((value) => value + 1);
  const current = () => trial.active && latest.current.trial === trial &&
    latest.current.scope.isCurrent();

  useEffect(() => {
    trial.open();
    return () => trial.close();
  }, [trial]);
  const view = trial.session.snapshot();
  useEffect(() => {
    if (!view.inbound) return undefined;
    const delay = view.inbound.deadlineMillis - Date.now();
    if (delay <= 0) return undefined;
    const timer = setTimeout(() => render((value) => value + 1), delay);
    return () => clearTimeout(timer);
  }, [view.inbound]);

  const mutation = useMutation({
    // Never queue an offline send to resume later or automatically retry.
    retry: false, gcTime: 0, networkMode: "always",
    mutationFn: async (kind: "review" | "send") => {
      if (!current()) throw new Error("Session changed.");
      if (kind === "review") {
        const ticket = trial.session.startReview(trial.eventId);
        refresh();
        try {
          const assertCurrent = await api.prepare(scope);
          if (!current()) return;
          assertCurrent();
          const review = await api.review(ticket.eventId, scope);
          if (current()) trial.session.acceptReview(ticket, review, Date.now());
        } catch {
          trial.session.failReview(ticket);
          throw new Error("Support request could not be reviewed.");
        }
      } else {
        // Resolve credentials/session first, then recheck the exact confirmation
        // and deadline immediately before consuming and dispatching the command.
        try {
          const assertCurrent = await api.prepare(scope);
          if (!current()) return;
          assertCurrent();
          const ticket = trial.session.takeConfirmedCommand(Date.now());
          refresh();
          assertCurrent();
          const result = await api.send(ticket.command, scope);
          if (current()) trial.session.acceptResult(ticket, result);
        } catch {
          throw new Error("Support reply outcome is unavailable.");
        }
      }
      // Do not retain private response bodies in TanStack mutation data.
    },
  });

  const run = async (kind: "review" | "send") => {
    if (!enabled || !current() || trial.busy) return;
    const lease = beginOperation();
    if (!lease) return;
    trial.start(); refresh();
    try {
      await mutation.mutateAsync(kind);
    } catch {
      if (current()) {
        trial.say(trial.session.snapshot().phase === "unknown" ?
          "The outcome is unconfirmed. Do not send again; request reconciliation." :
          "The action is unavailable. Review the request and current session again.");
      }
    } finally {
      trial.finish();
      mutation.reset();
      endOperation(lease);
      if (current()) refresh();
    }
  };
  const editReply = (body: string) => {
    if (trial.busy || !current()) return;
    trial.session.editReply(body); trial.say(""); refresh();
  };
  const confirm = (checked: boolean) => {
    if (trial.busy || !current()) return;
    try {
      if (checked) trial.session.confirmSupportRequest(Date.now());
      else trial.session.editReply(trial.session.snapshot().replyBody);
      trial.say("");
    } catch {
      trial.say("A current support request and reply are required.");
    }
    refresh();
  };
  const terminal = view.phase === "unknown" || view.phase === "sent";
  const expired = Boolean(view.inbound &&
    view.inbound.deadlineMillis <= Date.now());
  return {
    ...view, enabled, busy: trial.busy, error: trial.error,
    eventId: trial.eventId, expired, terminal,
    setEventId: (value: string) => {
      if (trial.busy || terminal || !current()) return;
      trial.target(value); refresh();
    },
    editReply, confirm,
    review: () => run("review"),
    send: () => run("send"),
  };
}
