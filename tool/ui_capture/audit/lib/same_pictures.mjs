// Captures whose pictures are byte for byte the same. Each capture is there to
// show something of its own, so one of a group does not show what its id says:
// a failed booking that looks like the normal page, or large text at the normal
// size. Two pages can fail or load with one picture, so only the captures of one
// page are compared. Some words in an id may change nothing on a still picture in the light
// theme; those captures are left out.
import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";

/** Groups of `{variant, ids}` with one picture, the largest first. */
export function samePictures(screens, runDir, rules) {
  const quiet = id => rules.samePictures.mayMatch.some(w => `_${id}_`.includes(`_${w}_`));
  const groups = new Map();
  for (const s of screens) {
    if (quiet(s.id)) continue;
    for (const v of s.variants) {
      const file = v.png && path.join(runDir, v.png);
      if (!file || !fs.existsSync(file)) continue;
      const key = `${s.routeIds?.[0]}|${v.label}|${crypto.createHash("sha256").update(fs.readFileSync(file)).digest("hex")}`;
      if (!groups.has(key)) groups.set(key, {variant: v.label, ids: []});
      groups.get(key).ids.push(s.id);
    }
  }
  return [...groups.values()].filter(g => g.ids.length > 1).sort((a, b) => b.ids.length - a.ids.length);
}
