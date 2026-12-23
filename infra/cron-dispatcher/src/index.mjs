// On-time dispatcher for this repository's scheduled GitHub Actions workflows
// (#2651, owner decision, 14 Dec 2026). GitHub starts the repository's
// scheduled runs 12-14 hours late, so this Cloudflare Worker, on the free
// Workers plan, dispatches the time-sensitive ones at their cron time through
// the workflow-dispatch API instead. Each workflow keeps its own `schedule:` as
// a fallback, which skips when the on-time dispatch already started
// (tool/ci/scheduled_dispatch_gate.mjs, or the workflow's once-a-day gate).
//
// One Cron Trigger (wrangler.toml) wakes the Worker at every minute any entry
// below needs; each wake dispatches the entries whose cron matches it. The
// pure parts are exported for infra/cron-dispatcher/dispatcher.test.mjs.
// Owner setup and deploy: infra/cron-dispatcher/README.md.

/** The branch every dispatch runs on. */
export const REF = "main";

/**
 * What the Worker dispatches, and when (UTC). Each daily cron is the
 * workflow's own `schedule` cron, and `inputs` make the dispatched run do
 * exactly what the scheduled run does (a test checks both against the
 * workflow files).
 */
export const DISPATCHES = Object.freeze([
  // Read-only, against prod: the schedule's own values, titled as the daily run.
  {
    workflow: "data-validation.yml",
    cron: "13 20 * * *",
    inputs: {scheduled: "true", environment: "prod", max_docs: "5000", fail_on_warning: "false"},
  },
  // The newest green main commit to dev, then prod.
  {workflow: "backend-deploy.yml", cron: "13 21 * * *", inputs: {scheduled: "true"}},
  // Both apps, both platforms, only when app sources changed since the last build.
  {workflow: "mobile-beta.yml", cron: "37 21 * * *", inputs: {scheduled: "true"}},
  // Its gate dispatches ci.yml as the "CI nightly" once per UTC day, from 02:00.
  {workflow: "ci-nightly.yml", cron: "23 2 * * *", inputs: {}},
  // Report-only, once per UTC day through their own gates.
  {workflow: "test-read-map.yml", cron: "41 3 * * *", inputs: {scheduled: "true"}},
  {workflow: "proof-reuse-daily.yml", cron: "17 5 * * *", inputs: {scheduled: "true"}},
  // Report-only prod watches, once per UTC day through their own gates: a late
  // fallback schedule skips only after today's check completed.
  {workflow: "app-check-watch.yml", cron: "23 4 * * *", inputs: {scheduled: "true"}},
  {workflow: "booking-check.yml", cron: "41 4 * * *", inputs: {scheduled: "true"}},
  // Hourly: the watchdog that reports a run that never started.
  {workflow: "cron-watchdog.yml", cron: "47 * * * *", inputs: {dry_run: "false"}},
]);

/**
 * Parses "M H * * *" (daily) or "M * * * *" (hourly) into {minute, hour},
 * hour null for hourly. Nothing else is supported.
 */
export function parseCron(cron) {
  const match = /^(\d{1,2}) (\d{1,2}|\*) \* \* \*$/u.exec(cron ?? "");
  if (!match) throw new Error(`Only "M H * * *" and "M * * * *" crons are supported, found "${cron}"`);
  const minute = Number(match[1]);
  const hour = match[2] === "*" ? null : Number(match[2]);
  if (minute > 59 || (hour !== null && hour > 23)) throw new Error(`Invalid cron "${cron}"`);
  return {minute, hour};
}

/** The minutes a single "M1,M2,... * * * *" trigger fires at. */
export function triggerMinutes(trigger) {
  const match = /^(\d{1,2}(?:,\d{1,2})*) \* \* \* \*$/u.exec(trigger ?? "");
  if (!match) throw new Error(`The trigger must be "M1,M2,... * * * *", found "${trigger}"`);
  return match[1].split(",").map(Number);
}

/** The entries due at `scheduledTime` (milliseconds; the trigger's minute, UTC). */
export function due(scheduledTime, dispatches = DISPATCHES) {
  const at = new Date(scheduledTime);
  return dispatches.filter((entry) => {
    const {minute, hour} = parseCron(entry.cron);
    return at.getUTCMinutes() === minute && (hour === null || at.getUTCHours() === hour);
  });
}

/** The workflow-dispatch API request for one entry. Pure: no network. */
export function dispatchRequest({repository, token, entry}) {
  if (!/^[\w.-]+\/[\w.-]+$/u.test(repository ?? "")) throw new Error("GITHUB_REPOSITORY must be owner/name");
  if (!token) throw new Error("The GITHUB_DISPATCH_TOKEN secret is not set (infra/cron-dispatcher/README.md)");
  return {
    url: `https://api.github.com/repos/${repository}/actions/workflows/${entry.workflow}/dispatches`,
    init: {
      method: "POST",
      headers: {
        "Accept": "application/vnd.github+json",
        "Authorization": `Bearer ${token}`,
        "Content-Type": "application/json",
        // GitHub refuses API requests without a User-Agent.
        "User-Agent": "catch-cron-dispatcher",
        "X-GitHub-Api-Version": "2022-11-28",
      },
      body: JSON.stringify({ref: REF, inputs: entry.inputs}),
    },
  };
}

/**
 * Dispatches every entry due at `scheduledTime`, each once: no retry, because
 * a dispatch GitHub accepted but answered with an error would run twice. A
 * failed one is left to the workflow's fallback schedule and the watchdog.
 *
 * @returns {Promise<Array<{workflow:string, ok:boolean, status:number|null, detail:string}>>}
 */
export async function dispatchDue({scheduledTime, repository, token, fetchImpl, dispatches = DISPATCHES}) {
  const results = [];
  for (const entry of due(scheduledTime, dispatches)) {
    try {
      const {url, init} = dispatchRequest({repository, token, entry});
      const response = await fetchImpl(url, init);
      // 204 No Content; 200 when GitHub returns the run's details.
      const ok = response.status === 204 || response.status === 200;
      results.push({workflow: entry.workflow, ok, status: response.status,
        detail: ok ? "dispatched" : (await response.text()).slice(0, 500)});
    } catch (error) {
      results.push({workflow: entry.workflow, ok: false, status: null, detail: String(error?.message ?? error)});
    }
  }
  return results;
}

export default {
  async scheduled(controller, env) {
    const results = await dispatchDue({scheduledTime: controller.scheduledTime, repository: env.GITHUB_REPOSITORY,
      token: env.GITHUB_DISPATCH_TOKEN, fetchImpl: fetch});
    for (const result of results) {
      console.log(`${result.ok ? "Dispatched" : "Failed"} ${result.workflow} on ${REF}` +
        (result.ok ? "" : ` (${result.status ?? "no response"}): ${result.detail}`));
    }
    const failed = results.filter((result) => !result.ok);
    // A thrown error marks the invocation failed in the Cloudflare dashboard.
    if (failed.length) throw new Error(`Dispatch failed for ${failed.map((result) => result.workflow).join(", ")}`);
  },
};
