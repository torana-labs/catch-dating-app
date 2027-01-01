// Which pictures of two runs are the same. The same pixels encode to the same
// PNG, so the files are compared byte for byte. Two runs of one commit must
// have no changed picture: one that changes shows the real time or date, or
// depends on what was drawn before it.
import fs from "node:fs";
import path from "node:path";

const pngs = report => new Map((report.screens ?? []).flatMap(s => (s.variants ?? []).filter(v => v.png).map(v => [`${s.id} @${v.label}`, v.png])));

/** `{same, changed}` over the pictures both runs have; `changed` names them. */
export function comparePictures(base, baseDir, current, runDir) {
  const before = pngs(base);
  const changed = [];
  let same = 0;
  for (const [name, png] of pngs(current)) {
    const old = before.get(name);
    if (!old || !fs.existsSync(path.join(baseDir, old)) || !fs.existsSync(path.join(runDir, png))) continue;
    if (fs.readFileSync(path.join(baseDir, old)).equals(fs.readFileSync(path.join(runDir, png)))) same += 1;
    else changed.push(name);
  }
  return {same, changed};
}
