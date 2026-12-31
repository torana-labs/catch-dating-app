#!/usr/bin/env node

import crypto from "node:crypto";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {spawnSync} from "node:child_process";
import {fileURLToPath} from "node:url";
import {fromRepo} from "../lib/repo_paths.mjs";

const defaultPolicyPath = fromRepo("tool/platform/mobile_package_policy.json");

function sha256(filePath) {
  const hash = crypto.createHash("sha256");
  hash.update(fs.readFileSync(filePath));
  return hash.digest("hex");
}

function artifactBinding(artifactPath) {
  const resolved = path.resolve(artifactPath);
  const stat = fs.lstatSync(resolved);
  if (!stat.isFile() || stat.isSymbolicLink()) return null;
  return {
    path: path.basename(resolved),
    sizeBytes: stat.size,
    sha256: sha256(resolved),
  };
}

function run(command, args) {
  const result = spawnSync(command, args, {encoding: "utf8"});
  if (result.status !== 0) {
    throw new Error(result.stderr || `${command} ${args.join(" ")} failed.`);
  }
  return result.stdout;
}

/**
 * Reads `unzip -v` output: each member's raw length and its compressed size in
 * the archive. Folder members and the header and total lines are left out.
 */
export function parseArchiveListing(listing) {
  const entries = [];
  for (const line of listing.split(/\r?\n/)) {
    const match = line.match(
      /^\s*(\d+)\s+\S+\s+(\d+)\s+\S+\s+\S+\s+\S+\s+[0-9a-f]{8}\s+(.+)$/iu,
    );
    if (!match) continue;
    entries.push({
      path: match[3].trim(),
      bytes: Number(match[1]),
      compressedBytes: Number(match[2]),
    });
  }
  return entries;
}

function archiveEntries(artifactPath) {
  return parseArchiveListing(run("unzip", ["-v", artifactPath]));
}

/**
 * The largest members and folders of a package, so a build log shows what
 * fills it. Sizes are ranked by compressed bytes, which are what the archive
 * budget counts; an expanded directory has none and ranks by raw bytes.
 * A folder is the first [depth] path segments of a member's directory.
 */
export function packageSizeBreakdown({entries, limit = 12, depth = 3}) {
  const weight = (entry) => entry.compressedBytes ?? entry.bytes ?? 0;
  const files = entries.filter((entry) => !entry.path.endsWith("/"));
  const folders = new Map();
  for (const entry of files) {
    const segments = entry.path.split("/").slice(0, -1).slice(0, depth);
    const key = segments.length > 0 ? `${segments.join("/")}/` : "(top level)";
    const folder = folders.get(key) ?? {path: key, files: 0, bytes: 0, compressedBytes: 0};
    folder.files += 1;
    folder.bytes += entry.bytes ?? 0;
    folder.compressedBytes += weight(entry);
    folders.set(key, folder);
  }
  const largest = (items) =>
    [...items]
      .sort((a, b) => weight(b) - weight(a) || a.path.localeCompare(b.path))
      .slice(0, limit);
  return {
    rankedBy: files.some((entry) => entry.compressedBytes !== undefined)
      ? "compressedBytes" : "bytes",
    largestFolders: largest(folders.values()),
    largestFiles: largest(files).map((entry) => ({
      path: entry.path,
      bytes: entry.bytes ?? 0,
      compressedBytes: weight(entry),
    })),
  };
}

function walkDirectory(root) {
  const entries = [];
  const visit = (directory) => {
    for (const entry of fs.readdirSync(directory, {withFileTypes: true})) {
      const absolute = path.join(directory, entry.name);
      if (entry.isDirectory()) visit(absolute);
      if (entry.isFile()) {
        entries.push({
          path: path.relative(root, absolute).split(path.sep).join("/"),
          bytes: fs.statSync(absolute).size,
        });
      }
    }
  };
  visit(root);
  return entries;
}

function extractedAppBinaries(artifactPath, entries) {
  const candidates = entries
    .map((entry) => entry.path)
    .filter((entryPath) =>
      /(?:^|\/)Frameworks\/App\.framework\/App$/u.test(entryPath) ||
      /\/lib\/[^/]+\/libapp\.so$/u.test(`/${entryPath}`)
    );
  if (candidates.length === 0) return [];

  if (fs.statSync(artifactPath).isDirectory()) {
    return candidates.map((entryPath) => path.join(artifactPath, entryPath));
  }

  const tempRoot = fs.mkdtempSync(path.join(os.tmpdir(), "catch-package-"));
  try {
    for (const candidate of candidates) {
      run("unzip", ["-qq", artifactPath, candidate, "-d", tempRoot]);
    }
    return candidates.map((candidate) => ({
      sourcePath: candidate,
      bytes: fs.statSync(path.join(tempRoot, candidate)).size,
      sha256: sha256(path.join(tempRoot, candidate)),
    }));
  } finally {
    fs.rmSync(tempRoot, {recursive: true, force: true});
  }
}

export function evaluatePackageReport({report, policy}) {
  const findings = [];
  const rolePolicy = policy.platforms?.[report.platform]?.[report.role];
  if (!rolePolicy) {
    return [`No package policy exists for ${report.platform}/${report.role}.`];
  }
  if (
    report.artifactKind === "archive" &&
    report.artifactBytes > rolePolicy.maxArtifactBytes
  ) {
    findings.push(
      `Artifact is ${report.artifactBytes} bytes; budget is ${rolePolicy.maxArtifactBytes}.`,
    );
  }
  if (report.uncompressedBytes > rolePolicy.maxUncompressedBytes) {
    findings.push(
      `Uncompressed payload is ${report.uncompressedBytes} bytes; budget is ${rolePolicy.maxUncompressedBytes}.`,
    );
  }
  for (const marker of policy.forbiddenEntries ?? []) {
    if (report.entries.some((entry) => entry.path.includes(marker))) {
      findings.push(`Production payload contains forbidden entry marker: ${marker}`);
    }
  }
  for (const marker of rolePolicy.forbiddenNativeEntries ?? []) {
    if (report.entries.some((entry) =>
      entry.path.toLowerCase().includes(marker.toLowerCase())
    )) {
      findings.push(`${report.role} payload contains forbidden native entry: ${marker}`);
    }
  }
  return findings;
}

export function packageBudgetHeadroom({report, policy}) {
  const limits = policy.platforms?.[report.platform]?.[report.role];
  if (!limits) return null;
  const metric = (measured, budget) => ({
    budgetBytes: budget,
    remainingBytes: budget - measured,
    remainingRatio: (budget - measured) / budget,
  });
  return {
    artifact: report.artifactKind === "archive"
      ? metric(report.artifactBytes, limits.maxArtifactBytes) : null,
    uncompressed: metric(report.uncompressedBytes, limits.maxUncompressedBytes),
  };
}

export function validatePackagePolicy(policy) {
  const findings = [];
  const requireBaselines =
    policy.baseline?.requireSignedArtifactMeasurements === true;
  const maxHeadroomRatio = policy.baseline?.maxBudgetHeadroomRatio;

  for (const [platform, roles] of Object.entries(policy.platforms ?? {})) {
    for (const [role, rolePolicy] of Object.entries(roles ?? {})) {
      for (const metric of ["ArtifactBytes", "UncompressedBytes"]) {
        const budgetKey = `max${metric}`;
        const baselineKey = `baseline${metric}`;
        const budget = rolePolicy[budgetKey];
        const baseline = rolePolicy[baselineKey];

        if (!Number.isFinite(budget) || budget <= 0) {
          findings.push(
            `${platform}/${role} ${budgetKey} must be a positive byte count.`,
          );
          continue;
        }
        if (requireBaselines && (!Number.isFinite(baseline) || baseline <= 0)) {
          findings.push(
            `${platform}/${role} ${baselineKey} must record a signed integration artifact.`,
          );
          continue;
        }
        if (!Number.isFinite(baseline) || baseline <= 0) continue;
        if (baseline > budget) {
          findings.push(
            `${platform}/${role} ${baselineKey} ${baseline} exceeds ${budgetKey} ${budget}.`,
          );
          continue;
        }
        if (
          Number.isFinite(maxHeadroomRatio) &&
          budget / baseline - 1 > maxHeadroomRatio
        ) {
          findings.push(
            `${platform}/${role} ${budgetKey} has more than ${Math.round(maxHeadroomRatio * 100)}% headroom over ${baselineKey}.`,
          );
        }
      }
    }
  }
  return findings;
}

export function comparePackageReports({consumer, host, policy}) {
  const findings = [];
  if (policy.comparison?.requireDifferentAppBinary) {
    const consumerBinaries = Array.isArray(consumer.appBinaries) ? consumer.appBinaries : [];
    const hostBinaries = Array.isArray(host.appBinaries) ? host.appBinaries : [];
    const platform = consumer.platform;
    const validPlatform = platform === host.platform && ["ios", "android"].includes(platform);
    if (!validPlatform) {
      findings.push("Consumer and Host package reports must use the same mobile platform.");
    }
    if (consumerBinaries.length === 0 || hostBinaries.length === 0) {
      findings.push("Consumer and Host package reports must each contain compiled app binaries.");
    }
    if (consumerBinaries.length !== hostBinaries.length) {
      findings.push("Consumer and Host package reports must contain the same app-binary count.");
    }
    if (platform === "ios" &&
        (consumerBinaries.length !== 1 || hostBinaries.length !== 1)) {
      findings.push("Each iOS package report must contain exactly one compiled app binary.");
    }
    const binaryShapeValid = validPlatform && consumerBinaries.length > 0 &&
      consumerBinaries.length === hostBinaries.length &&
      (platform !== "ios" || consumerBinaries.length === 1);
    const consumerHashes = consumerBinaries.map((entry) => entry.sha256).sort();
    const hostHashes = hostBinaries.map((entry) => entry.sha256).sort();
    if (binaryShapeValid && JSON.stringify(consumerHashes) === JSON.stringify(hostHashes)) {
      findings.push("Consumer and Host compiled app binaries are byte-identical.");
    }
  }
  if (policy.comparison?.requireDifferentEntrySet) {
    const consumerEntries = consumer.entries.map((entry) => entry.path).sort();
    const hostEntries = host.entries.map((entry) => entry.path).sort();
    if (JSON.stringify(consumerEntries) === JSON.stringify(hostEntries)) {
      findings.push("Consumer and Host package entry sets are identical.");
    }
  }
  return findings;
}

export function inspectArtifact({artifactPath, role, platform, policy}) {
  const bindingBefore = artifactBinding(artifactPath);
  const stats = fs.statSync(artifactPath);
  const entries = stats.isDirectory()
    ? walkDirectory(artifactPath)
    : archiveEntries(artifactPath);
  const rawBinaries = extractedAppBinaries(artifactPath, entries);
  const appBinaries = rawBinaries.map((entry) =>
    typeof entry === "string"
      ? {
          sourcePath: path.relative(artifactPath, entry),
          bytes: fs.statSync(entry).size,
          sha256: sha256(entry),
        }
      : entry
  );
  const bindingAfter = artifactBinding(artifactPath);
  if (JSON.stringify(bindingBefore) !== JSON.stringify(bindingAfter)) {
    throw new Error("Mobile artifact bytes changed during package-policy inspection.");
  }
  const report = {
    schemaVersion: "1.2.0",
    role,
    platform,
    artifact: path.basename(artifactPath),
    artifactBinding: bindingAfter,
    artifactKind: stats.isFile() ? "archive" : "expandedDirectory",
    sizeMetricDefinitions: {
      artifactBytes:
        stats.isFile()
          ? "Bytes in the signed compressed IPA or AAB archive."
          : "Sum of file bytes in the expanded directory; no archive was supplied.",
      uncompressedBytes:
        "Sum of the raw file lengths recorded in the archive or expanded directory.",
      storeDisplaySize:
        "Not measured. App Store and Play processed download/install estimates are not interchangeable with either repository metric.",
    },
    artifactBytes: stats.isFile()
      ? stats.size
      : entries.reduce((sum, entry) => sum + entry.bytes, 0),
    uncompressedBytes: entries.reduce((sum, entry) => sum + entry.bytes, 0),
    entryCount: entries.length,
    entries,
    sizeBreakdown: packageSizeBreakdown({entries}),
    appBinaries,
  };
  return {...report, budgetHeadroom: packageBudgetHeadroom({report, policy}),
    findings: evaluatePackageReport({report, policy})};
}

function valueAfter(args, flag) {
  const index = args.indexOf(flag);
  if (index === -1) return null;
  const value = args[index + 1];
  if (!value || value.startsWith("--")) throw new Error(`${flag} requires a value.`);
  return value;
}

function main() {
  const args = process.argv.slice(2);
  const policyPath = valueAfter(args, "--policy") ?? defaultPolicyPath;
  const policy = JSON.parse(fs.readFileSync(policyPath, "utf8"));
  const policyFindings = validatePackagePolicy(policy);
  if (policyFindings.length > 0) {
    console.error(
      JSON.stringify({policy: policyPath, findings: policyFindings}, null, 2),
    );
    process.exitCode = 1;
    return;
  }
  const compare = valueAfter(args, "--compare");

  if (compare) {
    const [consumerPath, hostPath] = compare.split(",");
    if (!consumerPath || !hostPath) {
      throw new Error("--compare requires consumer-report.json,host-report.json.");
    }
    const consumer = JSON.parse(fs.readFileSync(consumerPath, "utf8"));
    const host = JSON.parse(fs.readFileSync(hostPath, "utf8"));
    const findings = comparePackageReports({consumer, host, policy});
    console.log(JSON.stringify({consumer: consumerPath, host: hostPath, findings}, null, 2));
    if (findings.length > 0) process.exitCode = 1;
    return;
  }

  const artifactPath = valueAfter(args, "--artifact");
  const role = valueAfter(args, "--role");
  const platform = valueAfter(args, "--platform");
  const outputPath = valueAfter(args, "--output");
  if (!artifactPath || !["consumer", "host"].includes(role)) {
    throw new Error("--artifact and --role consumer|host are required.");
  }
  if (!["ios", "android"].includes(platform)) {
    throw new Error("--platform ios|android is required.");
  }
  const report = inspectArtifact({artifactPath, role, platform, policy});
  const rendered = `${JSON.stringify(report, null, 2)}\n`;
  if (outputPath) fs.writeFileSync(outputPath, rendered);
  process.stdout.write(
    outputPath
      ? `${JSON.stringify(
          {
            output: outputPath,
            role: report.role,
            platform: report.platform,
            artifactBytes: report.artifactBytes,
            uncompressedBytes: report.uncompressedBytes,
            budgetHeadroom: report.budgetHeadroom,
            entryCount: report.entryCount,
            sizeBreakdown: report.sizeBreakdown,
            appBinaries: report.appBinaries,
            findings: report.findings,
          },
          null,
          2,
        )}\n`
      : rendered,
  );
  if (report.findings.length > 0) process.exitCode = 1;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  main();
}
