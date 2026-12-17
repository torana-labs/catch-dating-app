import assert from "node:assert/strict";
import test from "node:test";
import {
  checkRulesDeploymentDrift,
  executeRulesDeploymentDriftCli,
  fetchRulesApiJson,
  normalizedRulesHash,
  normalizeRulesContent,
  parseArgs,
  resolveRulesAccessToken,
} from "./check_rules_deployment_drift.mjs";

const projectId = "catchdates-dev";
const firestoreRules = "rules_version = '2';\nservice cloud.firestore {}\n";
const storageRules = "rules_version = '2';\nservice firebase.storage {}\n";

test("normalized hashes ignore only BOM, line endings, trailing whitespace, and final blank lines", () => {
  const equivalent = "\uFEFFrules_version = '2';  \r\nservice cloud.firestore {}\t\r\n\r\n";
  assert.equal(
    normalizeRulesContent(equivalent),
    firestoreRules,
  );
  assert.equal(normalizedRulesHash(equivalent), normalizedRulesHash(firestoreRules));
  assert.notEqual(
    normalizedRulesHash("rules_version = '2';\nservice cloud.firestore { match /x/{id} {} }\n"),
    normalizedRulesHash(firestoreRules),
  );
});

test("active Firestore and every active Storage release match normalized committed content", async () => {
  const requests = [];
  const fetchJson = async (url) => {
    requests.push(url);
    if (url.includes("/releases?")) {
      const token = new URL(url).searchParams.get("pageToken");
      if (token == null) {
        return {
          releases: [{
            name: `projects/${projectId}/releases/unrelated`,
            rulesetName: `projects/${projectId}/rulesets/unrelated`,
          }],
          nextPageToken: "second-page",
        };
      }
      return {
        releases: [
          {
            name: `projects/${projectId}/releases/cloud.firestore`,
            rulesetName: `projects/${projectId}/rulesets/firestore-active`,
          },
          {
            name: `projects/${projectId}/releases/firebase.storage/${projectId}.appspot.com`,
            rulesetName: `projects/${projectId}/rulesets/storage-active`,
          },
        ],
      };
    }
    if (url.endsWith("/rulesets/firestore-active")) {
      return {
        name: `projects/${projectId}/rulesets/firestore-active`,
        source: {files: [{content: firestoreRules.replaceAll("\n", "\r\n"), name: "firestore.rules"}]},
      };
    }
    if (url.endsWith("/rulesets/storage-active")) {
      return {
        name: `projects/${projectId}/rulesets/storage-active`,
        source: {files: [{content: `${storageRules.trimEnd()}  \n\n`, name: "storage.rules"}]},
      };
    }
    throw new Error(`Unexpected URL: ${url}`);
  };

  const report = await checkRulesDeploymentDrift({
    accessToken: "test-token",
    fetchJson,
    projectId,
    targets: [
      {content: firestoreRules, database: "(default)", kind: "firestore", localPath: "firestore.rules"},
      {content: storageRules, kind: "storage", localPath: "storage.rules"},
    ],
  });

  assert.equal(report.status, "match");
  assert.equal(report.drift, false);
  assert.deepEqual(report.results.map((result) => result.status), ["match", "match"]);
  assert.equal(requests.filter((url) => url.includes("/releases?")).length, 2);
});

test("semantic source changes and missing active releases fail closed", async () => {
  const report = await checkRulesDeploymentDrift({
    accessToken: "test-token",
    fetchJson: async (url) => {
      if (url.includes("/releases?")) {
        return {releases: [{
          name: `projects/${projectId}/releases/cloud.firestore`,
          rulesetName: `projects/${projectId}/rulesets/firestore-old`,
        }]};
      }
      return {
        name: `projects/${projectId}/rulesets/firestore-old`,
        source: {files: [{content: "rules_version = '2';\nservice cloud.firestore { match /old/{id} {} }\n", name: "firestore.rules"}]},
      };
    },
    projectId,
    targets: [
      {content: firestoreRules, database: "(default)", kind: "firestore", localPath: "firestore.rules"},
      {content: storageRules, kind: "storage", localPath: "storage.rules"},
    ],
  });

  assert.equal(report.status, "drift");
  assert.deepEqual(report.results.map((result) => result.status), [
    "drift",
    "missing-release",
  ]);
});

test("missing credentials skip clearly without touching the Rules API", async () => {
  let fetchCalls = 0;
  const execution = await executeRulesDeploymentDriftCli(
    ["--project", projectId],
    {
      credentials: null,
      fetchJson: async () => {
        fetchCalls += 1;
        return {};
      },
      repoRoot: "/unused",
    },
  );

  assert.equal(execution.exitCode, 0);
  assert.equal(execution.report.status, "skipped");
  assert.match(execution.output, /^SKIP Firebase rules deployment drift:/u);
  assert.equal(fetchCalls, 0);
});

test("credential resolution prefers explicit tokens and treats unavailable gcloud as no credentials", () => {
  let calls = 0;
  assert.deepEqual(
    resolveRulesAccessToken({
      environment: {FIREBASE_RULES_ACCESS_TOKEN: " explicit-token "},
      runCommand: () => {
        calls += 1;
        return {status: 1, stderr: "should not run", stdout: ""};
      },
    }),
    {source: "FIREBASE_RULES_ACCESS_TOKEN", token: "explicit-token"},
  );
  assert.equal(calls, 0);
  assert.equal(
    resolveRulesAccessToken({
      environment: {},
      runCommand: () => ({status: 1, stderr: "not logged in", stdout: ""}),
    }),
    null,
  );
});

test("a cloud session's proxy gcloud token skips clearly without being sent", async () => {
  const cloudSession = {CLAUDE_CODE_REMOTE: "true", CLOUDSDK_AUTH_ACCESS_TOKEN: "proxy-token"};
  let gcloudCalls = 0;
  let fetchCalls = 0;
  const execution = await executeRulesDeploymentDriftCli(
    ["--project", projectId],
    {
      environment: cloudSession,
      fetchJson: async () => {
        fetchCalls += 1;
        return {};
      },
      repoRoot: "/unused",
      runCommand: () => {
        gcloudCalls += 1;
        return {status: 0, stderr: "", stdout: "proxy-token\n"};
      },
    },
  );

  assert.equal(execution.exitCode, 0);
  assert.equal(execution.report.status, "skipped");
  assert.equal(execution.report.reason, "unusable-credentials");
  assert.match(execution.output, /^SKIP Firebase rules deployment drift: this Claude Code cloud session's gcloud token/u);
  assert.equal(gcloudCalls, 0);
  assert.equal(fetchCalls, 0);
});

test("explicit tokens and non-cloud gcloud sessions still reach the Rules API", () => {
  assert.deepEqual(
    resolveRulesAccessToken({
      environment: {CLAUDE_CODE_REMOTE: "true", CLOUDSDK_AUTH_ACCESS_TOKEN: "proxy-token",
        FIREBASE_RULES_ACCESS_TOKEN: "explicit-token"},
      runCommand: () => assert.fail("gcloud must not run when a token is explicit"),
    }),
    {source: "FIREBASE_RULES_ACCESS_TOKEN", token: "explicit-token"},
  );
  for (const environment of [
    {CLOUDSDK_AUTH_ACCESS_TOKEN: "operator-token"},
    {CLAUDE_CODE_REMOTE: "true"},
  ]) {
    assert.deepEqual(
      resolveRulesAccessToken({
        environment,
        runCommand: ({args}) => ({status: args[1] === "application-default" ? 1 : 0,
          stderr: "", stdout: "gcloud-token\n"}),
      }),
      {source: "gcloud auth print-access-token", token: "gcloud-token"},
    );
  }
});

test("user credentials without a quota project retry once against the inspected project", async () => {
  const calls = [];
  const response = (status, payload) => ({
    ok: status === 200,
    status,
    text: async () => JSON.stringify(payload),
  });
  const fetchImpl = async (url, init) => {
    calls.push(init.headers["x-goog-user-project"] ?? null);
    return calls.length === 1 ?
      response(403, {error: {message: "The firebaserules.googleapis.com API requires a quota project, which is not set by default."}}) :
      response(200, {releases: []});
  };
  const url = `https://firebaserules.googleapis.com/v1/projects/${projectId}/releases`;
  assert.deepEqual(await fetchRulesApiJson(url, "token", {fetchImpl}), {releases: []});
  assert.deepEqual(calls, [null, projectId]);

  calls.length = 0;
  const denied = async (_url, init) => {
    calls.push(init.headers["x-goog-user-project"] ?? null);
    return response(403, {error: {message: "Permission denied"}});
  };
  await assert.rejects(fetchRulesApiJson(url, "token", {fetchImpl: denied}), /Permission denied/u);
  assert.deepEqual(calls, [null]);
});

// The deployed comparison: live rules against the commit of the environment's
// last delivered deploy:backend record (#2935's rules waited a day for the
// daily deploy, and every PR's check failed on them meanwhile).
const deployedRules = "rules_version = '2';\nservice cloud.firestore { match /old/{id} {} }\n";
const mergedRules = "rules_version = '2';\nservice cloud.firestore { match /new/{id} {} }\n";
const outOfBandRules = "rules_version = '2';\nservice cloud.firestore { match /console/{id} {} }\n";
const deployedSha = "4a0867dda9e03d482f3465a570315c8e5b5d0832";
const now = Date.parse("2026-12-17T16:30:00Z");

function liveRules({firestore, storage = storageRules}) {
  return async (url) => {
    if (url.includes("/releases?")) {
      return {releases: [
        {
          name: `projects/${projectId}/releases/cloud.firestore`,
          rulesetName: `projects/${projectId}/rulesets/firestore-live`,
        },
        {
          name: `projects/${projectId}/releases/firebase.storage/${projectId}.appspot.com`,
          rulesetName: `projects/${projectId}/rulesets/storage-live`,
        },
      ]};
    }
    if (url.endsWith("/rulesets/firestore-live")) {
      return {source: {files: [{content: firestore, name: "firestore.rules"}]}};
    }
    if (url.endsWith("/rulesets/storage-live")) {
      return {source: {files: [{content: storage, name: "storage.rules"}]}};
    }
    throw new Error(`Unexpected URL: ${url}`);
  };
}

// gh and git as the deploy records and history would answer them.
function deployRecords({
  deliveredAt = "2026-12-17T01:59:11Z",
  firestoreAtDeployed = deployedRules,
  ghFails = false,
  gitHasCommit = true,
  records = [{id: 2, sha: deployedSha, statuses: [{created_at: deliveredAt, state: "success"}]}],
} = {}) {
  const calls = [];
  const atDeployed = {"firestore.rules": firestoreAtDeployed, "storage.rules": storageRules};
  const runCommand = (spec) => {
    calls.push(spec);
    if (spec.command === "git" && spec.args[0] === "show") {
      const [sha, file] = spec.args[1].split(":");
      if (!gitHasCommit || sha !== deployedSha) return {status: 128, stderr: "bad object", stdout: ""};
      return {status: 0, stderr: "", stdout: atDeployed[file]};
    }
    if (spec.command === "gh") {
      if (ghFails) return {status: 4, stderr: "gh: To get started with GitHub CLI, please run: gh auth login", stdout: ""};
      const apiPath = spec.args.find((arg) => arg.startsWith("repos/"));
      if (apiPath.includes("/contents/")) {
        const file = apiPath.split("/contents/")[1].split("?")[0];
        return {status: 0, stderr: "", stdout: atDeployed[file]};
      }
      const statusMatch = apiPath.match(/deployments\/(\d+)\/statuses/u);
      if (statusMatch) {
        const record = records.find((candidate) => String(candidate.id) === statusMatch[1]);
        return {status: 0, stderr: "", stdout: JSON.stringify(record.statuses)};
      }
      const page = Number(new URL(`https://x/${apiPath}`).searchParams.get("page"));
      const listed = page === 1 ? records.map(({id, sha}) => ({id, sha})) : [];
      return {status: 0, stderr: "", stdout: JSON.stringify(listed)};
    }
    throw new Error(`Unexpected command: ${spec.command} ${spec.args.join(" ")}`);
  };
  return {calls, runCommand};
}

function checkoutWith(firestore) {
  return [
    {content: firestore, database: "(default)", kind: "firestore", localPath: "firestore.rules"},
    {content: storageRules, kind: "storage", localPath: "storage.rules"},
  ];
}

function runDeployed(argv, {checkout, live, records}) {
  return executeRulesDeploymentDriftCli(argv, {
    credentials: {source: "test", token: "test-token"},
    fetchJson: liveRules({firestore: live}),
    now: () => now,
    repoRoot: new URL("../..", import.meta.url).pathname,
    runCommand: records.runCommand,
    targets: checkoutWith(checkout),
  });
}

test("--env compares with the deployed commit by default; --project and the deploy workflow compare with the checkout", () => {
  assert.equal(parseArgs(["--env", "dev"]).against, "deployed");
  assert.equal(parseArgs(["--env", "dev", "--against", "tree"]).against, "tree");
  assert.equal(parseArgs(["--project", projectId]).against, "tree");
  assert.throws(
    () => parseArgs(["--project", projectId, "--against", "deployed"]),
    /--against deployed needs --env/u,
  );
  assert.throws(() => parseArgs(["--env", "dev", "--against", "main"]), /--against must be/u);
});

test("a merged rules change the daily deploy has not delivered yet is pending, not drift (#2935)", async () => {
  const records = deployRecords();
  const execution = await runDeployed(["--env", "dev"], {
    checkout: mergedRules,
    live: deployedRules,
    records,
  });

  assert.equal(execution.exitCode, 0);
  assert.equal(execution.report.status, "pending-deploy");
  assert.equal(execution.report.against, "deployed");
  assert.equal(execution.report.deployedSha, deployedSha);
  assert.deepEqual(execution.report.results.map((result) => result.status), ["pending-deploy", "match"]);
  assert.match(execution.output, /Compared with the last delivered deploy:backend commit 4a0867dda9e0/u);
  assert.match(execution.output, /Pending deploy:/u);
  const apiCalls = records.calls.filter((spec) => spec.command === "gh").map((spec) => spec.args[1]);
  assert.ok(apiCalls[0].includes("environment=dev&task=deploy:backend"));
});

test("live rules changed outside the deploy workflow fail against the deployed commit", async () => {
  const execution = await runDeployed(["--env", "dev"], {
    checkout: deployedRules,
    live: outOfBandRules,
    records: deployRecords(),
  });

  assert.equal(execution.exitCode, 1);
  assert.equal(execution.report.status, "drift");
  assert.deepEqual(execution.report.results.map((result) => result.status), ["drift", "match"]);
  assert.match(execution.output, /changed outside the deploy workflow/u);
});

test("a hand deploy of a PR's rules fails too: live matches the checkout but not the deployed commit", async () => {
  const execution = await runDeployed(["--env", "dev"], {
    checkout: mergedRules,
    live: mergedRules,
    records: deployRecords(),
  });

  assert.equal(execution.exitCode, 1);
  assert.deepEqual(execution.report.results.map((result) => result.status), ["drift", "match"]);
});

test("a change still undelivered after a deploy window fails: the daily deploy is not delivering", async () => {
  const execution = await runDeployed(["--env", "dev"], {
    checkout: mergedRules,
    live: deployedRules,
    records: deployRecords({deliveredAt: "2026-12-15T21:30:00Z"}),
  });

  assert.equal(execution.exitCode, 1);
  assert.equal(execution.report.status, "drift");
  assert.deepEqual(execution.report.results.map((result) => result.status), ["undelivered", "match"]);
  assert.match(execution.output, /older than 30 hours/u);

  const widened = await runDeployed(["--env", "dev", "--max-deploy-age-hours", "48"], {
    checkout: mergedRules,
    live: deployedRules,
    records: deployRecords({deliveredAt: "2026-12-15T21:30:00Z"}),
  });
  assert.equal(widened.exitCode, 0);
});

test("only a delivered record counts: a newer failed or running deploy is passed over", async () => {
  const records = deployRecords({records: [
    {id: 3, sha: "f".repeat(40), statuses: [{created_at: "2026-12-17T02:10:00Z", state: "failure"}]},
    {id: 2, sha: deployedSha, statuses: [
      {created_at: "2026-12-17T02:05:00Z", state: "inactive"},
      {created_at: "2026-12-17T01:59:11Z", state: "success"},
    ]},
  ]});
  const execution = await runDeployed(["--env", "dev"], {
    checkout: mergedRules,
    live: deployedRules,
    records,
  });

  assert.equal(execution.exitCode, 0);
  assert.equal(execution.report.deployedSha, deployedSha);
  assert.equal(execution.report.deliveredAt, "2026-12-17T01:59:11Z");
});

test("the deployed sources come from GitHub when local history lacks the commit", async () => {
  const records = deployRecords({gitHasCommit: false});
  const execution = await runDeployed(["--env", "dev"], {
    checkout: mergedRules,
    live: deployedRules,
    records,
  });

  assert.equal(execution.exitCode, 0);
  assert.equal(execution.report.status, "pending-deploy");
  assert.ok(records.calls.some((spec) =>
    spec.command === "gh" && spec.args.some((arg) => arg.includes(`/contents/firestore.rules?ref=${deployedSha}`))));
});

test("without the deploy record the check compares with the checkout and says so", async () => {
  const execution = await runDeployed(["--env", "dev"], {
    checkout: mergedRules,
    live: deployedRules,
    records: deployRecords({ghFails: true}),
  });

  assert.equal(execution.exitCode, 1);
  assert.equal(execution.report.against, "tree");
  assert.match(execution.report.fallbackReason, /GitHub deployments lookup failed/u);
  assert.match(execution.output, /Deployed commit unknown .*; compared with this checkout\./u);
});

test("--against tree, as the deploy workflow verifies, compares with the checkout and reads no record", async () => {
  const records = deployRecords();
  const verified = await runDeployed(["--env", "dev", "--against", "tree"], {
    checkout: mergedRules,
    live: mergedRules,
    records,
  });
  assert.equal(verified.exitCode, 0);
  assert.equal(verified.report.status, "match");
  assert.equal(records.calls.length, 0);

  const notYet = await runDeployed(["--env", "dev", "--against", "tree"], {
    checkout: mergedRules,
    live: deployedRules,
    records,
  });
  assert.equal(notYet.exitCode, 1);
});
