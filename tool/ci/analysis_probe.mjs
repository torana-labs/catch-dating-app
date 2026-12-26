// Temporary: measures which files and findings each way of running the analyzer covers.
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import {analyzeCompletely} from "./complete_dart_analysis.mjs";
import {buildWorkspaceAnalysisPlan} from "./check_flutter_workspace_analysis.mjs";

const [mode, planted] = [process.argv[2], process.argv[3] === "planted"];
const root = process.cwd();
const steps = buildWorkspaceAnalysisPlan().steps.filter((step) => step.phase === "analyze" && step.command === "node");
const each = steps.map((step) => ({name: step.directory || ".", cwd: path.join(root, step.directory),
  targets: step.args.slice(1).filter((arg, index, all) => !arg.startsWith("--") && all[index - 1] !== "--format")}))
  .map((group) => ({...group, targets: group.targets.length ? group.targets : ["."]}));
const groups = {
  root: [{name: "root", cwd: root, targets: ["."]}],
  each,
  combined: [{name: "combined", cwd: root, targets: [".", "packages/catch_ui", "widgetbook"]}],
}[mode];
if (planted) {
  for (const {cwd} of each) {
    fs.mkdirSync(path.join(cwd, "lib"), {recursive: true});
    fs.mkdirSync(path.join(cwd, "test"), {recursive: true});
    const body = `import 'package:flutter/widgets.dart';

int zzProbeBroken = 'x';
const zzProbeQuotes = "a";
void zzProbeRun() {
  runApp(const SizedBox.shrink());
}

class ZzProbe extends StatelessWidget {
  const ZzProbe({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(13),
    child: Container(color: const Color(0xFF112233), child: const Text('x', style: TextStyle(fontSize: 13))),
  );
}
`;
    fs.writeFileSync(path.join(cwd, "lib/zz_probe.dart"), body);
    fs.writeFileSync(path.join(cwd, "test/zz_probe_test.dart"), body.replaceAll("ZzProbe", "ZzTestProbe") +
      "\nFuture<void> zzFlush() => Future<void>.delayed(Duration.zero);\n");
  }
}
let least = Infinity;
const available = () => Number(fs.readFileSync("/proc/meminfo", "utf8").match(/MemAvailable:\s+(\d+)/u)[1]) / 1048576;
const sampler = setInterval(() => { least = Math.min(least, available()); }, 1000);
const files = {};
const findings = new Set();
const timings = [];
const started = Date.now();
const queue = [...groups];
await Promise.all(Array.from({length: 3}, async () => {
  for (let group = queue.shift(); group; group = queue.shift()) {
    const at = Date.now();
    const ledger = await analyzeCompletely({cwd: group.cwd, targets: group.targets, timeoutSeconds: 1500});
    timings.push([group.name, (Date.now() - at) / 1000]);
    for (const [file, count] of ledger.notifications) files[path.relative(root, file)] = Math.max(files[path.relative(root, file)] ?? 0, count);
    for (const error of ledger.diagnostics()) {
      findings.add([error.severity, error.code, path.relative(root, error.location.file), error.location.startLine, error.location.startColumn].join("|"));
    }
  }
}));
clearInterval(sampler);
fs.mkdirSync("build/ci", {recursive: true});
fs.writeFileSync("build/ci/probe.json", JSON.stringify({mode, planted, seconds: (Date.now() - started) / 1000,
  leastAvailableGb: least, totalGb: os.totalmem() / 2 ** 30, cpus: os.cpus().length, timings, files, findings: [...findings].sort()}));
console.log(mode, planted, `${(Date.now() - started) / 1000}s`, `files ${Object.keys(files).length}`, `findings ${findings.size}`, `least free ${least.toFixed(1)} GB`);
