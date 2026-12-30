import {normalizeSymbol, reactSymbolFiles} from "../../design/component_concepts.mjs";
import {roleNouns} from "../../design/lib/component_naming.mjs";
import {isNonProductionSource} from "./react_component_graph.mjs";

// Blueprint Phase 7d: every exported React component maps to a registry
// concept, a T4 owner, or deletion. Ownership and deletion are measured from
// the reference graph; only judgments (is this export an implementation of a
// registered contract?) are recorded, in the surface registries.

const sharedLayerPattern = /^(?:website\/src\/shared\/(?:ui|site)\/|admin\/src\/shared\/ui\/|packages\/web-ui\/src\/)/u;
const surfacePrefixPattern = /^(?:Admin|Website|Marketing|Public|Shared)(?=[A-Z])/u;
// React T4 components: surface-registry entries drawn in @catch/web-ui (D18).
const t4SourcePattern = /^packages\/web-ui\/src\/components\//u;
const aliasPattern = /^[A-Z][A-Za-z0-9]*$/u;

/** A surface registry entry as comparedWith names it: `<surface>:<entry id>`. */
export function surfaceEntryRef(surface, id) {
  return `${surface}:${id}`;
}

function isReactT4Entry(entry) {
  return t4SourcePattern.test(entry.source ?? "") && !entry.componentId;
}

/** The area a source file belongs to; shared areas pass ownership through. */
export function areaOf(file) {
  let match = file.match(/^(website|admin)\/src\/features\/([^/]+)\//u);
  if (match) return `${match[1]}:features/${match[2]}`;
  match = file.match(/^(website|admin)\/src\/(shared|app)\//u);
  if (match) return `${match[1]}:${match[2]}`;
  match = file.match(/^(website|admin)\/src\/[^/]+$/u);
  if (match) return `${match[1]}:app`;
  // The Next App Router tree (website/app) is the website's app shell too.
  match = file.match(/^(website|admin)\/app\//u);
  if (match) return `${match[1]}:app`;
  match = file.match(/^(website|admin)\/src\/([^/]+)\//u);
  if (match) return `${match[1]}:${match[2]}`;
  if (file.startsWith("packages/web-ui/")) return "web-ui";
  return file;
}

export function isPassThroughArea(area) {
  return area === "web-ui" || /:shared$/u.test(area);
}

export function isSharedLayerFile(file) {
  return sharedLayerPattern.test(file);
}

/** Registry owner values ("features/x", "app") as graph areas. */
export function ownerArea(surface, owner) {
  return `${surface}:${owner}`;
}

/**
 * Builds the inventory. `surfaceRegistries` maps a surface id ("website",
 * "admin") to its parsed registry document.
 */
export function buildReactComponentInventory({graph, registry, surfaceRegistries}) {
  const components = new Map(graph.components.map((component) => [component.id, component]));
  // Public registry names can alias one declaration; references use that declaration.
  const declarationId = (id) => components.get(id)?.declarationId ?? id;
  const consumers = new Map();
  const uses = new Map();
  for (const reference of graph.references) {
    if (isNonProductionSource(reference.file)) continue;
    push(consumers, reference.to, reference);
    if (reference.from.includes("::")) push(uses, reference.from, reference.to);
  }
  const declarationsInFile = new Map();
  for (const reference of graph.references) {
    for (const id of [reference.from, reference.to]) {
      if (id.includes("::")) push(declarationsInFile, id.split("::")[0], id);
    }
  }
  for (const component of graph.components) push(declarationsInFile, component.file, declarationId(component.id));

  const ownersOf = memoizedOwners({consumers, declarationsInFile});
  const contracts = new Map(registry.components.map((component) => [component.id, component]));
  const reactImplementations = new Map();
  const implementationsOf = new Map();
  for (const contract of registry.components) {
    const react = contract.react;
    if (!react) continue;
    for (const [symbol, file] of reactSymbolFiles(react)) {
      const id = declarationId(`${file}::${symbol}`);
      reactImplementations.set(id, contract.id);
      push(implementationsOf, contract.id, id);
    }
  }
  const entries = new Map();
  const entriesByRef = new Map();
  const t4Entries = new Map();
  const problems = [];
  for (const [surface, document] of Object.entries(surfaceRegistries)) {
    for (const entry of document.components ?? []) {
      const key = `${entry.source}::${entry.exportName}`;
      entries.set(key, {...entry, surface});
      entriesByRef.set(surfaceEntryRef(surface, entry.id), {...entry, surface, key});
      if (entry.componentId) push(implementationsOf, entry.componentId, declarationId(key));
      problems.push(...aliasProblems({entry, surface}));
      if (!isReactT4Entry(entry)) continue;
      const ref = surfaceEntryRef(surface, entry.id);
      t4Entries.set(ref, entry);
      push(implementationsOf, ref, declarationId(key));
    }
  }
  problems.push(...crossT4AliasProblems(t4Entries));
  const candidateIndex = conceptCandidateIndex(registry, t4Entries);
  // A catch-to-surface comparison lives only on the contract's own record
  // (surfaceComparisons), so a lane adding a component writes no shared file.
  const recordDecisions = new Map();
  for (const contract of registry.components) {
    for (const comparison of contract.surfaceComparisons ?? []) {
      push(recordDecisions, comparison.entry, contract.id);
    }
  }
  const rows = [];

  for (const component of graph.components) {
    const area = areaOf(component.file);
    const owners = [...ownersOf(declarationId(component.id))].sort();
    const entry = entries.get(component.id) ?? null;
    const row = {
      id: component.id,
      surface: component.surface,
      name: component.name,
      file: component.file,
      line: component.line,
      area,
      owners,
      registryEntry: entry ? entry.id : null,
      mapping: null,
      candidates: [],
    };
    const reactConcept = reactImplementations.get(declarationId(component.id));
    if (reactConcept) {
      row.mapping = {kind: "concept", componentId: reactConcept};
    } else if (entry?.componentId) {
      row.mapping = {kind: "adapter", componentId: entry.componentId};
    } else if (owners.length === 0) {
      row.mapping = {kind: "delete", reason: "no production consumer"};
    } else if (area === "web-ui" && entry) {
      // Blueprint D18: the library draws. A component one surface renders stays
      // in @catch/web-ui as that surface's registered T4 entry.
      row.mapping = {kind: "t4", owner: owners.length === 1 ? owners[0] : `${entry.surface}:shared`};
    } else if (!isPassThroughArea(area)) {
      row.mapping = {kind: "t4", owner: area};
    } else if (area !== "web-ui" && owners.length === 1 && /:app$/u.test(owners[0])) {
      // The app shell wraps every page, so what it mounts from the surface's
      // shared layer (a provider whose hook the features call, the page root)
      // serves all of them. Moving it into app/ would only force features to
      // import from the shell.
      row.mapping = {kind: "t4", owner: owners[0]};
    } else if (owners.length === 1) {
      // A single-use shared export is debt until it is a registered T4
      // component in @catch/web-ui (D18), never moved into its feature.
      row.mapping = {kind: "t4", owner: owners[0], move: true};
    } else if (area === "web-ui") {
      problems.push(
        `${component.id}: @catch/web-ui export rendered by ${owners.join(", ")} implements no registered contract; ` +
        "add its react record to a T1/T2 contract, or register it as T4 in the registry of the one surface that renders it",
      );
    } else {
      row.mapping = {kind: "t4", owner: area};
    }

    if (isSharedLayerFile(component.file) && row.mapping?.kind !== "concept" && row.mapping?.kind !== "adapter" && owners.length > 0) {
      const used = uses.get(declarationId(component.id)) ?? [];
      const rendersImplementationOf = (contractId) =>
        used.some((target) => (implementationsOf.get(contractId) ?? []).includes(target));
      const isImplementationOf = (contractId) => (implementationsOf.get(contractId) ?? []).includes(declarationId(component.id));
      const open = new Map();
      if (owners.length > 1) {
        for (const [contractId, reason] of nameCandidates(component.name, candidateIndex)) {
          if (!rendersImplementationOf(contractId) && !isImplementationOf(contractId)) open.set(contractId, reason);
        }
      }
      for (const target of used) {
        const contractId = reactImplementations.get(target);
        if (contractId && !open.has(contractId)) open.set(contractId, `renders ${target.split("::")[1]}`);
      }
      const ref = entry ? surfaceEntryRef(entry.surface, entry.id) : null;
      const compared = new Set([...(entry?.comparedWith ?? []), ...(ref ? recordDecisions.get(ref) ?? [] : [])]);
      row.candidates = [...open].map(([contractId, reason]) => ({contractId, reason, decided: compared.has(contractId)}));
      // A library export records its decisions in the registry that owns it.
      const registryFile = entry ? `design/${entry.surface}/components.json`
        : component.surface === "web-ui" ? "the surface registry of the one surface that renders it"
        : `design/${component.surface}/components.json`;
      for (const candidate of row.candidates.filter((item) => !item.decided)) {
        const t4 = t4Entries.get(candidate.contractId);
        problems.push(t4
          ? `${component.id}: ${candidate.reason} matches ${candidate.contractId} (${t4.exportName}); render or extend ` +
            `that T4, or record comparedWith with comparisonReason (it does not) in ${registryFile}`
          : `${component.id}: ${candidate.reason} matches ${candidate.contractId}; record componentId ` +
            `(it implements the contract) in ${registryFile}, or ` +
            (ref ? `surfaceComparisons {"entry": "${ref}", "reason": ...} (it does not) in ` +
              `design/components/catch/${candidate.contractId}.json`
              : `register it there, then record surfaceComparisons (it does not) in design/components/catch/${candidate.contractId}.json`),
        );
      }
    }
    if (entry) problems.push(...entryProblems({entry, row, t4Entries, contracts}));
    rows.push(row);
  }
  problems.push(...recordComparisonProblems({registry, entriesByRef, rows}));

  for (const [key, entry] of entries) {
    if (!components.has(key)) continue;
    if (entry.componentId && !contracts.has(entry.componentId)) {
      problems.push(`${key}: unknown componentId ${entry.componentId}`);
    }
  }
  problems.push(...crossSurfaceOverlapProblems(rows));
  return {rows: rows.sort((left, right) => compare(left.id, right.id)), problems: [...new Set(problems)].sort(), summary: summarize(rows)};
}

function entryProblems({entry, row, t4Entries, contracts}) {
  const problems = [];
  const label = `design/${entry.surface}/components.json:${entry.id}`;
  if (entry.componentId && entry.comparedWith) {
    problems.push(`${label}: componentId and comparedWith are exclusive; an export either implements a contract or is compared with it`);
  }
  if (entry.comparedWith) {
    if (typeof entry.comparisonReason !== "string" || entry.comparisonReason.trim().length < 20) {
      problems.push(`${label}: comparedWith needs a comparisonReason that names the differing responsibility`);
    }
    for (const contractId of entry.comparedWith) {
      if (contracts.has(contractId)) {
        problems.push(`${label}: comparedWith names contract ${contractId}; a comparison with a catch contract lives only on ` +
          `its record, as surfaceComparisons {"entry": "${surfaceEntryRef(entry.surface, entry.id)}", "reason": ...} in ` +
          `design/components/catch/${contractId}.json`);
      } else if (!t4Entries.has(contractId)) {
        problems.push(`${label}: comparedWith names unknown surface T4 entry ${contractId}`);
      }
      else if (!row.candidates.some((candidate) => candidate.contractId === contractId)) {
        problems.push(`${label}: comparedWith ${contractId} is not a measured candidate; remove the stale comparison`);
      }
    }
  }
  const owners = row.owners;
  if (row.area === "web-ui" && !entry.componentId) {
    const foreign = owners.filter((owner) => !owner.startsWith(`${entry.surface}:`));
    if (foreign.length > 0) {
      problems.push(`${label}: T4 component registered for ${entry.surface} is also rendered by ${foreign.join(", ")}; promote it to a T1/T2 contract`);
    }
  }
  if (entry.surface !== "admin") return problems;
  if (entry.kind === "feature-component" && row.mapping?.kind !== "adapter") {
    const expected = ownerArea("admin", entry.owner);
    if (owners.length > 0 && (owners.length !== 1 || owners[0] !== expected)) {
      problems.push(`${label}: feature-component owned by ${entry.owner} is rendered by ${owners.join(", ")}`);
    }
  }
  if (entry.kind === "shared-primitive" && owners.length === 1) {
    problems.push(`${label}: only ${owners[0]} renders ${entry.exportName}; record it as a feature-component of that owner`);
  }
  return problems;
}

// Exact-name exports in both surfaces' shared layers are one responsibility
// until the registry says otherwise.
/** The decisions a contract records about surface exports: known, reasoned, live, single. */
function recordComparisonProblems({registry, entriesByRef, rows}) {
  const problems = [];
  const rowsById = new Map(rows.map((row) => [row.id, row]));
  for (const contract of registry.components) {
    const label = `design/components/catch/${contract.id}.json`;
    const seen = new Set();
    for (const {entry: ref, reason} of contract.surfaceComparisons ?? []) {
      if (seen.has(ref)) problems.push(`${label}: surfaceComparisons names ${ref} twice`);
      seen.add(ref);
      if (typeof reason !== "string" || reason.trim().length < 20) {
        problems.push(`${label}: surfaceComparisons ${ref} needs a reason that names the differing responsibility`);
      }
      const entry = entriesByRef.get(ref);
      if (!entry) {
        problems.push(`${label}: surfaceComparisons names unknown surface entry ${ref}`);
        continue;
      }
      if (entry.componentId) {
        problems.push(`${label}: surfaceComparisons ${ref} has componentId ${entry.componentId}; an export either implements a contract or is compared with it`);
      }
      const row = rowsById.get(entry.key);
      if (!row?.candidates.some((candidate) => candidate.contractId === contract.id)) {
        problems.push(`${label}: surfaceComparisons ${ref} is not a measured candidate; remove the stale comparison`);
      }
    }
  }
  return problems;
}

function crossSurfaceOverlapProblems(rows) {
  const byName = new Map();
  for (const row of rows) {
    if (!isSharedLayerFile(row.file) || row.surface === "web-ui" || row.owners.length === 0) continue;
    push(byName, row.name, row);
  }
  const problems = [];
  for (const [name, group] of byName) {
    const surfaces = new Set(group.map((row) => row.surface));
    if (surfaces.size < 2) continue;
    const contractsFor = new Set(group.map((row) => row.mapping?.componentId ?? null));
    if (contractsFor.size === 1 && !contractsFor.has(null)) continue;
    problems.push(`website and admin both export ${name} (${group.map((row) => row.id).join(", ")}); point both at one contract with componentId`);
  }
  return problems;
}

// Aliases are search names a new export might take instead of the owner's name.
function aliasProblems({entry, surface}) {
  if (entry.aliases === undefined) return [];
  const label = `design/${surface}/components.json:${entry.id}`;
  if (!isReactT4Entry(entry)) {
    return [`${label}: aliases belong only to React T4 entries drawn in packages/web-ui/src/components`];
  }
  const aliases = Array.isArray(entry.aliases) ? entry.aliases : [];
  const problems = [];
  if (aliases.length === 0) problems.push(`${label}: aliases must be a non-empty array; omit the field instead`);
  const seen = new Set();
  for (const alias of aliases) {
    if (typeof alias !== "string" || !aliasPattern.test(alias)) {
      problems.push(`${label}: alias ${JSON.stringify(alias)} must be PascalCase`);
    } else if (seen.has(alias)) {
      problems.push(`${label}: duplicate alias ${alias}`);
    } else if (normalizeSymbol(alias) === normalizeSymbol(entry.exportName)) {
      problems.push(`${label}: alias ${alias} repeats exportName ${entry.exportName}`);
    }
    seen.add(alias);
  }
  return problems;
}

// An alias that is another T4's own name would steer that T4's callers away from it.
function crossT4AliasProblems(t4Entries) {
  const owners = new Map([...t4Entries].map(([ref, entry]) => [normalizeSymbol(entry.exportName), ref]));
  const problems = [];
  for (const [ref, entry] of t4Entries) {
    for (const alias of Array.isArray(entry.aliases) ? entry.aliases : []) {
      const owner = owners.get(normalizeSymbol(alias));
      if (owner && owner !== ref) {
        problems.push(`design/${ref.split(":")[0]}/components.json:${entry.id}: alias ${alias} is the name of T4 ${owner}; remove it`);
      }
    }
  }
  return problems;
}

function conceptCandidateIndex(registry, t4Entries = new Map()) {
  const eligible = registry.components.filter((component) =>
    ["T1", "T2"].includes(component.tier) && ["L2", "L3", "L4"].includes(component.level));
  const byName = new Map();
  const byRoleNoun = new Map();
  const addName = (name, id) => {
    if (!name) return;
    const key = normalizeSymbol(name);
    if (!byName.has(key)) byName.set(key, []);
    if (!byName.get(key).includes(id)) byName.get(key).push(id);
  };
  for (const contract of eligible) {
    for (const name of [contract.dart?.symbol, ...(contract.aliases ?? [])]) addName(name, contract.id);
    if (contract.roleNoun) push(byRoleNoun, contract.roleNoun, contract.id);
  }
  // React T4s steer by name and alias only; they declare no role noun.
  for (const [ref, entry] of t4Entries) {
    for (const name of [entry.exportName, ...(Array.isArray(entry.aliases) ? entry.aliases : [])]) addName(name, ref);
  }
  const redirects = registry.roleNounRedirects ?? {};
  const nouns = [...new Set([...roleNouns, ...Object.keys(redirects)])]
    .sort((left, right) => right.length - left.length);
  return {byName, byRoleNoun, redirects, nouns};
}

/** Contracts a component name could be an implementation of. */
export function nameCandidates(name, index) {
  const out = new Map();
  const stripped = name.replace(surfacePrefixPattern, "");
  for (const value of [name, stripped]) {
    for (const contractId of index.byName.get(normalizeSymbol(value)) ?? []) {
      if (!out.has(contractId)) out.set(contractId, `name ${name}`);
    }
  }
  const noun = index.nouns.find((candidate) => stripped === candidate || stripped.endsWith(candidate));
  if (noun) {
    const targets = roleNouns.includes(noun) ? [noun] : index.redirects[noun] ?? [];
    for (const target of targets) {
      for (const contractId of index.byRoleNoun.get(target) ?? []) {
        if (!out.has(contractId)) out.set(contractId, `role noun ${noun}`);
      }
    }
  }
  return out;
}

function memoizedOwners({consumers, declarationsInFile}) {
  const cache = new Map();
  const visit = (id, stack) => {
    if (cache.has(id)) return cache.get(id);
    if (stack.has(id)) return new Set();
    stack.add(id);
    const owners = new Set();
    for (const reference of consumers.get(id) ?? []) {
      const area = areaOf(reference.file);
      if (!isPassThroughArea(area)) {
        owners.add(area);
        continue;
      }
      // A shared consumer passes ownership through to its own consumers.
      const through = reference.from.includes("::")
        ? [reference.from]
        : [...new Set(declarationsInFile.get(reference.from) ?? [])];
      for (const next of through) for (const owner of visit(next, stack)) owners.add(owner);
    }
    stack.delete(id);
    if (stack.size === 0) cache.set(id, owners);
    return owners;
  };
  return (id) => visit(id, new Set());
}

function summarize(rows) {
  const summary = {};
  for (const row of rows) {
    const kind = row.mapping ? (row.mapping.move ? "t4-move" : row.mapping.kind) : "unmapped";
    summary[row.surface] ??= {};
    summary[row.surface][kind] = (summary[row.surface][kind] ?? 0) + 1;
  }
  return summary;
}

function push(map, key, value) {
  if (!map.has(key)) map.set(key, []);
  map.get(key).push(value);
}

function compare(left, right) {
  return left < right ? -1 : left > right ? 1 : 0;
}
