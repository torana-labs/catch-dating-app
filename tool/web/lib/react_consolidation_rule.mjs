import fs from "node:fs";
import path from "node:path";
import {measureAll} from "../../design/consolidation_gates.mjs";

/**
 * The consolidation scorecard's web gates, each with what to do instead. All
 * of them stand at zero, so any measured identity is refused: there is no
 * recorded list to add it to.
 */
const libraryGates = [
  ["t1WithoutStyledReact", "a T1 contract needs a drawn component in packages/web-ui, with its react record"],
  ["priorityWithoutStyledReact", "a contract on the priorityT2 list needs a drawn component in packages/web-ui, with its react record"],
  ["headlessControls", "a control in packages/web-ui draws itself; it may not leave the look to its caller"],
  ["t1WithoutCatalogParity", "every Widgetbook state needs a web answer: the same state in the ready story, or a react.storybook.flutterStates entry"],
];

/** Style sheets under a website or Admin source tree; library components carry their own CSS. */
export function pageStyleSheets(root) {
  const files = [];
  const walk = (relative) => {
    for (const entry of fs.readdirSync(path.join(root, relative), {withFileTypes: true})) {
      const file = `${relative}/${entry.name}`;
      if (entry.isDirectory()) {
        if (entry.name !== "node_modules") walk(file);
      } else if (file.endsWith(".css")) files.push(file);
    }
  };
  for (const surface of ["website", "admin"]) walk(`${surface}/src`);
  return files.sort();
}

export function consolidationFindings({measures, inventory, styleSheets}) {
  const findings = [];
  for (const [measure, remedy] of libraryGates) {
    const measured = measures[measure];
    if (!Array.isArray(measured?.ids)) throw new Error(`${measure}: missing canonical measure`);
    for (const id of measured.ids) findings.push(`${id}: ${remedy}`);
  }
  for (const row of inventory.rows) {
    if (row.mapping?.kind === "adapter") {
      findings.push(`${row.id}: wraps ${row.mapping.componentId}; render the @catch/web-ui component itself, and add what it lacks to that component`);
    } else if (row.mapping?.kind === "t4" && row.mapping.move === true) {
      findings.push(`${row.id}: only ${row.mapping.owner} renders this shared component; register it as that surface's T4 component in packages/web-ui, or keep it in its feature`);
    }
  }
  for (const file of styleSheets) {
    findings.push(`${file}: pages carry no CSS of their own; draw with @catch/web-ui, or style the component in its own module there`);
  }
  return findings.sort();
}

/** Called only by the existing check; scorecard --json inventory stays read-only. */
export function checkConsolidation({root, inventory}) {
  const definition = JSON.parse(fs.readFileSync(path.join(root, "design/components/consolidation_gates.json"), "utf8"));
  // measureAll asks the adoption tool for --json inventory, which does not
  // invoke this check again.
  return consolidationFindings({
    measures: measureAll({root, priorityIds: definition.priorityT2}), inventory, styleSheets: pageStyleSheets(root),
  });
}
