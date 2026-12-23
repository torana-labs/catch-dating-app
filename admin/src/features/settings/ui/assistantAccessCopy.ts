import {adminAgentAreas} from "../../../generated/adminActionCatalog";

const list = new Intl.ListFormat("en", {type: "conjunction"});
/** Above this many permissions, a row names their areas instead. */
const NAMED = 4;

/** "Finance reports and Refunds and payment problems", or the areas when there are many. Null for none. */
export function adminPermissionsLine(ids: readonly string[]): string | null {
  const held = adminAgentAreas.flatMap((area) => area.permissions
    .filter((permission) => ids.includes(permission.id)).map((permission) => ({area: area.title, title: permission.title})));
  if (!held.length) return null;
  if (held.length <= NAMED) return list.format(held.map(({title}) => title));
  return `${held.length} permissions in ${list.format([...new Set(held.map(({area}) => area))])}`;
}
