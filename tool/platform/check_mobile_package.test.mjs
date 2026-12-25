import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {spawnSync} from "node:child_process";
import {
  comparePackageReports,
  evaluatePackageReport,
  inspectArtifact,
  packageBudgetHeadroom,
  packageSizeBreakdown,
  parseArchiveListing,
  validatePackagePolicy,
} from "./check_mobile_package.mjs";

const policy = {
  forbiddenEntries: ["flutter_assets/assets/fixtures/"],
  platforms: {
    ios: {
      host: {
        maxArtifactBytes: 100,
        maxUncompressedBytes: 200,
        forbiddenNativeEntries: ["health.framework"],
      },
    },
  },
  comparison: {
    requireDifferentAppBinary: true,
    requireDifferentEntrySet: true,
  },
};

test("package policy enforces budgets and role-forbidden payload", () => {
  const findings = evaluatePackageReport({
    policy,
    report: {
      role: "host",
      platform: "ios",
      artifactKind: "archive",
      artifactBytes: 101,
      uncompressedBytes: 201,
      entries: [
        {path: "Payload/App/Frameworks/health.framework/health"},
        {path: "Payload/App/flutter_assets/assets/fixtures/person.jpg"},
      ],
    },
  });
  assert.equal(findings.length, 4);
});

test("expanded app directories enforce payload size but not archive size", () => {
  const findings = evaluatePackageReport({
    policy,
    report: {
      role: "host",
      platform: "ios",
      artifactKind: "expandedDirectory",
      artifactBytes: 101,
      uncompressedBytes: 199,
      entries: [],
    },
  });
  assert.deepEqual(findings, []);
});

test("cross-role comparison rejects identical compiled products", () => {
  const report = {
    platform: "ios",
    appBinaries: [{sha256: "same"}],
    entries: [{path: "Payload/App"}],
  };
  assert.deepEqual(
    comparePackageReports({consumer: report, host: report, policy}),
    [
      "Consumer and Host compiled app binaries are byte-identical.",
      "Consumer and Host package entry sets are identical.",
    ],
  );
});

test("cross-role comparison fails closed on missing or asymmetric binaries", () => {
  const findings = comparePackageReports({
    consumer: {platform: "android", appBinaries: [], entries: [{path: "consumer"}]},
    host: {
      platform: "android",
      appBinaries: [{sha256: "host"}],
      entries: [{path: "host"}],
    },
    policy,
  });
  assert.deepEqual(findings, [
    "Consumer and Host package reports must each contain compiled app binaries.",
    "Consumer and Host package reports must contain the same app-binary count.",
  ]);
});

test("signed-package baselines must fit inside bounded budget headroom", () => {
  const calibratedPolicy = {
    baseline: {
      requireSignedArtifactMeasurements: true,
      maxBudgetHeadroomRatio: 0.2,
    },
    platforms: {
      ios: {
        host: {
          baselineArtifactBytes: 100,
          maxArtifactBytes: 130,
          baselineUncompressedBytes: 200,
          maxUncompressedBytes: 199,
        },
      },
    },
  };
  assert.deepEqual(validatePackagePolicy(calibratedPolicy), [
    "ios/host maxArtifactBytes has more than 20% headroom over baselineArtifactBytes.",
    "ios/host baselineUncompressedBytes 200 exceeds maxUncompressedBytes 199.",
  ]);
});

test("legacy test policies may omit signed baselines", () => {
  assert.deepEqual(validatePackagePolicy(policy), []);
});


test("headroom reports remaining capacity, exact limits, overruns, and expanded payloads", () => {
  const report = {role: "host", platform: "ios", artifactKind: "archive",
    artifactBytes: 80, uncompressedBytes: 200};
  assert.deepEqual(packageBudgetHeadroom({report, policy}), {
    artifact: {budgetBytes: 100, remainingBytes: 20, remainingRatio: 0.2},
    uncompressed: {budgetBytes: 200, remainingBytes: 0, remainingRatio: 0},
  });
  assert.equal(packageBudgetHeadroom({report: {...report, artifactBytes: 110}, policy}).artifact.remainingBytes, -10);
  assert.equal(packageBudgetHeadroom({report: {...report, artifactKind: "expandedDirectory"}, policy}).artifact, null);
  assert.equal(packageBudgetHeadroom({report: {...report, role: "missing"}, policy}), null);
});

test("an archive listing gives each member's raw and compressed size", () => {
  const listing = [
    "Archive:  app.aab",
    " Length   Method    Size  Cmpr    Date    Time   CRC-32   Name",
    "--------  ------  ------- ---- ---------- ----- --------  ----",
    "       0  Stored        0   0% 12-24-2026 21:45 00000000  base/lib/",
    "    1000  Defl:N      400  60% 12-24-2026 21:45 1a2b3c4d  base/lib/arm64-v8a/libapp.so",
    "      50  Stored       50   0% 12-24-2026 21:45 0A0B0C0D  base/assets/a file with spaces.txt",
    "--------          -------  ---                            -------",
    "    1050              450  57%                            3 files",
  ].join("\n");
  assert.deepEqual(parseArchiveListing(listing), [
    {path: "base/lib/", bytes: 0, compressedBytes: 0},
    {path: "base/lib/arm64-v8a/libapp.so", bytes: 1000, compressedBytes: 400},
    {path: "base/assets/a file with spaces.txt", bytes: 50, compressedBytes: 50},
  ]);
});

test("the size breakdown ranks folders and files by compressed size", () => {
  const breakdown = packageSizeBreakdown({
    limit: 2,
    entries: [
      {path: "base/lib/", bytes: 0, compressedBytes: 0},
      {path: "base/lib/arm64-v8a/libapp.so", bytes: 1000, compressedBytes: 400},
      {path: "base/lib/arm64-v8a/libflutter.so", bytes: 500, compressedBytes: 300},
      {path: "base/lib/x86_64/libapp.so", bytes: 900, compressedBytes: 450},
      {path: "base/assets/flutter_assets/fonts/a.ttf", bytes: 2000, compressedBytes: 100},
      {path: "BundleConfig.pb", bytes: 10, compressedBytes: 10},
    ],
  });
  assert.equal(breakdown.rankedBy, "compressedBytes");
  assert.deepEqual(breakdown.largestFolders, [
    {path: "base/lib/arm64-v8a/", files: 2, bytes: 1500, compressedBytes: 700},
    {path: "base/lib/x86_64/", files: 1, bytes: 900, compressedBytes: 450},
  ]);
  assert.deepEqual(breakdown.largestFiles, [
    {path: "base/lib/x86_64/libapp.so", bytes: 900, compressedBytes: 450},
    {path: "base/lib/arm64-v8a/libapp.so", bytes: 1000, compressedBytes: 400},
  ]);
});

test("an expanded directory ranks by raw size", () => {
  const breakdown = packageSizeBreakdown({
    entries: [{path: "Runner.app/Frameworks/App.framework/App", bytes: 70}, {path: "Info.plist", bytes: 5}],
  });
  assert.equal(breakdown.rankedBy, "bytes");
  assert.deepEqual(breakdown.largestFolders.map((folder) => folder.path), [
    "Runner.app/Frameworks/App.framework/",
    "(top level)",
  ]);
});

test("a real archive is inspected with its breakdown and unchanged totals", (t) => {
  if (spawnSync("zip", ["-v"]).status !== 0 || spawnSync("unzip", ["-v"]).status !== 0) {
    t.skip("zip and unzip are not installed");
    return;
  }
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-package-test-"));
  try {
    fs.mkdirSync(path.join(root, "base/lib/arm64-v8a"), {recursive: true});
    fs.writeFileSync(path.join(root, "base/lib/arm64-v8a/libapp.so"), "a".repeat(5000));
    fs.writeFileSync(path.join(root, "base/note.txt"), "hello");
    const archive = path.join(root, "app.aab");
    const zipped = spawnSync("zip", ["-qr", archive, "base"], {cwd: root});
    assert.equal(zipped.status, 0);
    const report = inspectArtifact({
      artifactPath: archive,
      role: "host",
      platform: "android",
      policy: {platforms: {android: {host: {maxArtifactBytes: 1e6, maxUncompressedBytes: 1e6}}}},
    });
    assert.equal(report.uncompressedBytes, 5005);
    assert.equal(report.appBinaries.length, 1);
    assert.equal(report.appBinaries[0].bytes, 5000);
    assert.equal(report.sizeBreakdown.largestFolders[0].path, "base/lib/arm64-v8a/");
    assert.ok(report.sizeBreakdown.largestFolders[0].compressedBytes < 5000);
    assert.deepEqual(report.findings, []);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
});
