import fs from "node:fs";
import path from "node:path";

/** Shared discovery for the Admin validator generator and catalog parity check. */
export function adminCallableNames(source) {
  const direct = [...source.matchAll(/\(\s*functions,\s*["'](admin[A-Z][A-Za-z0-9]+)["']\s*\)/gu)];
  const wrappers = [...source.matchAll(/\bcall(?:<[^()]+>)?\s*\(\s*["'](admin[A-Z][A-Za-z0-9]+)["']/gu)];
  // A callable named before the admin prefix existed (for example
  // manageCommercialTerms) is an admin callable when the console reaches it
  // through the validated invokeAdminCallable boundary.
  const named = [...source.matchAll(/\binvokeAdminCallable(?:<[^()]+>)?\s*\(\s*["']([a-z][A-Za-z0-9]+)["']/gu)];
  // `const name = "adminX"`, then `httpsCallable(functions, name)`.
  const passed = new Set([...source.matchAll(/\(\s*functions,\s*([A-Za-z_$][\w$]*)\s*\)/gu)].map(match => match[1]));
  const held = [...source.matchAll(/\bconst\s+([A-Za-z_$][\w$]*)\s*=\s*["'](admin[A-Z][A-Za-z0-9]+)["']/gu)]
    .filter(([, variable]) => passed.has(variable)).map(([match, , name]) => [match, name]);
  return [...new Set([...direct, ...wrappers, ...named, ...held].map(match => match[1]))].sort();
}

export function readAdminCallableSources(repoRoot) {
  const sources = [];
  const walk = directory => {
    for (const entry of fs.readdirSync(directory, {withFileTypes: true})) {
      const file = path.join(directory, entry.name);
      if (entry.isDirectory()) {
        if (entry.name !== "generated") walk(file);
      } else if (/\.tsx?$/u.test(entry.name) && !/\.(?:test|stories)\./u.test(entry.name)) {
        const source = fs.readFileSync(file, "utf8");
        // Admin calls go through shared/api/httpsCallable; one guarded protocol builds its own request.
        if (/from "(?:firebase\/functions|(?:\.{1,2}\/)+(?:shared\/api\/)?httpsCallable)"/u.test(source)) sources.push(source);
      }
    }
  };
  walk(path.join(repoRoot, "admin/src"));
  return sources.join("\n");
}
