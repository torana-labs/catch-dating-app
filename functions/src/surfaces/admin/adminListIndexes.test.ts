import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {test} from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {adminListAdminRoleAssignmentsHandler} from "./adminUserRoles";
import {adminListEventDetailsHandler} from "./eventDetails";
import {adminListExternalEventDetailsHandler} from "./externalEventDetails";
import {adminListOrganizerDetailsHandler} from "./organizerDetails";
import {listSalesInboundIntents} from "../../domain/sales/intents";

// Firestore refuses a filtered, sorted query without an index, and only once
// somebody uses that filter. So this runs every combination of each list's
// filters through its real handler and checks the query against
// firestore.indexes.json, by Firestore's own rule: indexes that end in the
// same sort combine, so one index per filter covers every combination.

type Direction = "ASCENDING" | "DESCENDING";
interface Shape {collection: string; equal: string[];
  sort: Array<[string, Direction]>}
type Input = Record<string, unknown>;

const root = resolve(__dirname, "../../../..");
const indexes = (JSON.parse(readFileSync(
  resolve(root, "firestore.indexes.json"), "utf8")) as {indexes: Array<{
    collectionGroup: string; queryScope: string; fields: Array<{
      fieldPath: string; order?: string; mode?: string;
      arrayConfig?: string}>}>}).indexes
  .filter((index) => index.queryScope === "COLLECTION")
  .map((index) => ({collection: index.collectionGroup,
    fields: index.fields.map((field) => [field.fieldPath,
      field.order ?? field.mode ?? field.arrayConfig] as [string, string])}));

/** The sort with the document id that Firestore adds at the end. */
const whole = (sort: Array<[string, string]>) =>
  sort.some(([field]) => field === "__name__") || !sort.length ? sort :
    [...sort, ["__name__", (sort.at(-1) as [string, string])[1]] as
      [string, string]];

function covered({collection, equal, sort}: Shape): boolean {
  if (!sort.length) return true;
  const wanted = whole(sort);
  // One field, with ids in the same order, is indexed without being asked.
  if (!equal.length && wanted.length === 2 && wanted[0][1] === wanted[1][1]) {
    return true;
  }
  const usable = indexes.flatMap((index) => {
    if (index.collection !== collection) return [];
    const at = index.fields.findIndex(([field, mode]) =>
      field === wanted[0][0] && mode === wanted[0][1]);
    if (at < 0) return [];
    const filters = index.fields.slice(0, at).map(([field]) => field);
    return JSON.stringify(whole(index.fields.slice(at))) ===
      JSON.stringify(wanted) &&
      filters.every((field) => equal.includes(field)) ? [filters] : [];
  });
  return equal.length ?
    equal.every((field) => usable.some((filters) => filters.includes(field))) :
    usable.length > 0;
}

/** Answers every read with nothing and keeps the first query it was sent. */
function recorder() {
  const shapes: Shape[] = [];
  const nameOf = (field: unknown) => typeof field === "string" ? field :
    "__name__";
  const query = (shape: Shape): unknown => ({
    where: (field: unknown, op: string) => query(["<", "<=", ">", ">="]
      .includes(op) ? shape :
      {...shape, equal: [...shape.equal, nameOf(field)]}),
    orderBy: (field: unknown, direction = "asc") => query({...shape,
      sort: [...shape.sort, [nameOf(field),
        direction === "desc" ? "DESCENDING" : "ASCENDING"]]}),
    limit: () => query(shape),
    get: async () => {
      shapes.push(shape);
      return {docs: [], size: 0, empty: true};
    },
  });
  return {shapes, db: {collection: (collection: string) =>
    query({collection, equal: [], sort: []})} as unknown as
      FirebaseFirestore.Firestore};
}

/** Every way to use or leave out each filter. */
const combinations = (filters: Record<string, unknown[]>): Input[] =>
  Object.entries(filters).reduce<Input[]>((inputs, [key, values]) =>
    inputs.flatMap((input) => [input,
      ...values.map((value) => ({...input, [key]: value}))]), [{}]);

const cities = {citySlug: ["in-mp-indore"], citySlugs: [["in-mp-indore",
  "in-mh-mumbai"]]};
const windows = {timeWindow: ["upcoming", "past", "all"]};
const request = (data: Input) => ({data, auth: {uid: "owner-uid",
  token: {admin: true, adminOwner: true}}}) as unknown as
    CallableRequest<unknown>;

const LISTS: Record<string, {filters: Record<string, unknown[]>;
  read(db: FirebaseFirestore.Firestore, input: Input): Promise<unknown>}> = {
    events: {filters: {...cities, ...windows, query: ["run"],
      organizerId: ["org-one"], activityKind: ["padel"], status: ["active"]},
    read: (db, input) => adminListEventDetailsHandler(request(input),
      {firestore: () => db} as never)},
    externalEvents: {filters: {citySlug: ["mumbai"],
      citySlugs: [["mumbai", "indore"]], ...windows,
      publicationStatus: ["public"], status: ["active"]},
    read: (db, input) => adminListExternalEventDetailsHandler(request(input),
      {firestore: () => db} as never)},
    organizers: {filters: {...cities, query: ["run"],
      publishStatus: ["draft"], appVisibility: ["hidden"]},
    read: (db, input) => adminListOrganizerDetailsHandler(request(input),
      {firestore: () => db} as never)},
    adminRoleAssignments: {filters: {status: ["active", "all"]},
      read: (db, input) => adminListAdminRoleAssignmentsHandler(
        request(input), {firestore: () => db} as never)},
    salesInboundIntents: {filters: {status: ["linked"]},
      read: (db, input) => listSalesInboundIntents(db,
        {uid: "owner-uid", roles: ["adminOwner"]} as never, input)},
  };

for (const [collection, {filters, read}] of Object.entries(LISTS)) {
  test(`every filter of the ${collection} list has its index`, async () => {
    const missing = new Set<string>();
    for (const input of combinations(filters)) {
      const {db, shapes} = recorder();
      await read(db, input);
      const [shape] = shapes;
      assert.equal(shape?.collection, collection);
      if (!covered(shape)) {
        missing.add(`${shape.equal.join(" + ") || "no filter"}, sorted by ${
          shape.sort.map((part) => part.join(" ")).join(", ")}`);
      }
    }
    assert.deepEqual([...missing], []);
  });
}
