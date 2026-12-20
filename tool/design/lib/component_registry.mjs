// The component registry, read and written in one place. It is split into one
// file per record, so two lanes that add components, or members of the same
// component, share no file:
//
//   design/components/catch.components.json        the header: $schema, version,
//                                                  sourceOfTruth,
//                                                  interactionContracts and
//                                                  roleNounRedirects
//   design/components/catch/<id>.json              one component
//   design/components/members/<id>/<member>.json   one member of that component
//
// A component that has members keeps `"contract": {..., "members": []}` in its
// own file, so the members return to the same place in the record; the loader
// fills the list from members/<id>/. A component without the key gets it at the
// end of its contract when its first member file lands.
//
// Every tool calls loadComponentRegistry, which assembles the same
// {...header, components: [...]} object the single file used to hold, with
// components and members in file-name order. Schema validation runs on that
// object, so every rule of catch.components.schema.json still applies.
import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";

import {repoRoot} from "../../lib/repo_paths.mjs";
import {readSplitRegistry, SplitRegistryError} from "../../lib/split_registry.mjs";

/** The registry's header file, which `$schema` and the docs name. */
export const registryPath = "design/components/catch.components.json";
/** One `<id>.json` per component. */
export const componentsDir = "design/components/catch";
/** One `<id>/` folder of `<member-id>.json` files per component with members. */
export const membersDir = "design/components/members";

/** The repository paths that make up the registry, as git pathspecs. */
export const registryInputs = [registryPath, componentsDir, membersDir];

const componentSpec = Object.freeze({
  index: registryPath,
  collections: [{
    field: "components",
    dir: componentsDir,
    kind: "array",
    key: (component) => component.id,
    stem: (component) => component.id,
  }],
});

const byName = (a, b) => (a < b ? -1 : a > b ? 1 : 0);
const stableJson = (value) => `${JSON.stringify(value, null, 2)}\n`;

/** The file that holds component [id]. */
export const componentFile = (id) => `${componentsDir}/${id}.json`;
/** The file that holds member [memberId] of component [componentId]. */
export const memberFile = (componentId, memberId) => `${membersDir}/${componentId}/${memberId}.json`;

/** Whether the repository at [root] has a component registry. */
export function hasComponentRegistry(root = repoRoot) {
  return fs.existsSync(path.join(root, registryPath));
}

function readJson(root, relative) {
  let source;
  try {
    source = fs.readFileSync(path.join(root, relative), "utf8");
  } catch (error) {
    throw new Error(`${relative} cannot be read: ${error.message}`);
  }
  try {
    return JSON.parse(source);
  } catch (error) {
    throw new Error(`${relative} is not valid JSON: ${error.message}`);
  }
}

// members/<id>/ for every component that has member files, in name order.
function readMembers(root, componentIds) {
  const absolute = path.join(root, membersDir);
  const members = new Map();
  if (!fs.existsSync(absolute)) return members;
  for (const entry of fs.readdirSync(absolute, {withFileTypes: true}).sort((a, b) => byName(a.name, b.name))) {
    const folder = `${membersDir}/${entry.name}`;
    if (!entry.isDirectory()) throw new Error(`${folder} is a file; ${membersDir}/ holds one folder per component.`);
    if (!componentIds.has(entry.name)) {
      throw new Error(`${folder}/ holds members of ${entry.name}, which has no ${componentFile(entry.name)}.`);
    }
    const files = fs.readdirSync(path.join(absolute, entry.name), {withFileTypes: true});
    const records = files.sort((a, b) => byName(a.name, b.name)).map((file) => {
      const relative = `${folder}/${file.name}`;
      if (file.isDirectory() || !file.name.endsWith(".json")) {
        throw new Error(`${relative}: only .json member files belong here.`);
      }
      const member = readJson(root, relative);
      if (typeof member.id !== "string" || `${member.id}.json` !== file.name) {
        throw new Error(`${relative}: name the file after the member's id${typeof member.id === "string" ? `, ${member.id}.json` : ""}.`);
      }
      if (!member.id.startsWith(`${entry.name}.`)) {
        throw new Error(`${relative}: the member ${member.id} belongs under ${entry.name}, so its id starts with ${entry.name}.`);
      }
      return member;
    });
    if (records.length === 0) throw new Error(`${folder}/ has no member files.`);
    members.set(entry.name, records);
  }
  return members;
}

/**
 * The assembled registry of the repository at [root].
 *
 * Components come back sorted by file name, which is their id, and each
 * component's members likewise. The order records were authored in is not
 * kept, so no reader may depend on it: sort, or look records up by id.
 */
export function loadComponentRegistry(root = repoRoot) {
  let registry;
  try {
    registry = readSplitRegistry(root, componentSpec);
  } catch (error) {
    if (error instanceof SplitRegistryError) throw new Error(error.message);
    throw error;
  }
  registry.components ??= [];
  const members = readMembers(root, new Set(registry.components.map((component) => component.id)));
  for (const component of registry.components) {
    const inline = component.contract?.members;
    if (Array.isArray(inline) && inline.length > 0) {
      throw new Error(`${componentFile(component.id)}: contract.members stays []; each member lives in ${membersDir}/${component.id}/.`);
    }
    const own = members.get(component.id);
    if (own === undefined) continue;
    component.contract ??= {};
    component.contract.members = own;
  }
  return registry;
}

/** The assembled registry's components, or [] when it has none. */
export function loadComponentRecords(root = repoRoot) {
  return loadComponentRegistry(root).components;
}

/**
 * How [component] is stored: its own file's text, with contract.members left
 * as [], and one text per member file. The keys are repository paths.
 */
export function componentFiles(component) {
  const members = component.contract?.members ?? [];
  const stored = members.length === 0 ? component :
    {...component, contract: {...component.contract, members: []}};
  return new Map([
    [componentFile(component.id), stableJson(stored)],
    ...members.map((member) => [memberFile(component.id, member.id), stableJson(member)]),
  ]);
}

/** Every file of [registry] ({...header, components}), keyed by repository path. */
export function registryFiles(registry) {
  const {components = [], ...header} = registry;
  return new Map([
    [registryPath, stableJson(header)],
    ...components.flatMap((component) => [...componentFiles(component)]),
  ]);
}

/**
 * Writes [registry] to the repository at [root] as loadComponentRegistry reads
 * it back, replacing any registry already there. Fixtures seed registries
 * through here.
 */
export function writeComponentRegistry(root, registry) {
  for (const dir of [componentsDir, membersDir]) {
    fs.rmSync(path.join(root, dir), {recursive: true, force: true});
  }
  for (const [relative, text] of registryFiles(registry)) {
    const file = path.join(root, relative);
    fs.mkdirSync(path.dirname(file), {recursive: true});
    fs.writeFileSync(file, text);
  }
}

/** Every file that makes up the registry at [root], header first, in name order. */
export function listRegistryFiles(root = repoRoot) {
  const walk = (relative) => {
    const absolute = path.join(root, relative);
    if (!fs.existsSync(absolute)) return [];
    return fs.readdirSync(absolute, {withFileTypes: true})
      .sort((a, b) => byName(a.name, b.name))
      .flatMap((entry) => entry.isDirectory() ? walk(`${relative}/${entry.name}`) : [`${relative}/${entry.name}`]);
  };
  return [registryPath, ...walk(componentsDir), ...walk(membersDir)];
}

/**
 * Moves components still written inline in the header out to their own files
 * and leaves the header with its own fields. An existing identical file is
 * kept; a different one is refused, so no edit is lost. The migration ran this,
 * and it resolves a merge that brought inline records back.
 */
export function splitInlineComponents(root = repoRoot) {
  const header = readJson(root, registryPath);
  if (!Object.hasOwn(header, "components")) return [];
  const {components, ...rest} = header;
  const files = [...registryFiles({...rest, components})];
  const written = [];
  const conflicts = [];
  for (const [relative, text] of files) {
    const file = path.join(root, relative);
    if (relative === registryPath) continue;
    if (fs.existsSync(file)) {
      if (fs.readFileSync(file, "utf8") !== text) conflicts.push(relative);
      continue;
    }
    fs.mkdirSync(path.dirname(file), {recursive: true});
    fs.writeFileSync(file, text);
    written.push(relative);
  }
  if (conflicts.length > 0) {
    for (const relative of written) fs.rmSync(path.join(root, relative));
    throw new Error(`These records differ from the inline copy in ${registryPath}; merge each by hand:\n${conflicts.map((file) => `  ${file}`).join("\n")}`);
  }
  fs.writeFileSync(path.join(root, registryPath), stableJson(rest));
  return written;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2);
  try {
    if (args.length === 1 && args[0] === "--split") {
      const written = splitInlineComponents();
      console.log(`${registryPath}: ${written.length} inline records moved to their own files.`);
    } else if (args.length === 1 && args[0] === "--json") {
      process.stdout.write(`${JSON.stringify(loadComponentRegistry())}\n`);
    } else {
      console.error("Usage: node tool/design/lib/component_registry.mjs --split | --json");
      process.exit(64);
    }
  } catch (error) {
    console.error(error.message);
    process.exit(1);
  }
}
