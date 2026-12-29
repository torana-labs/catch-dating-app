/** An in-memory Firestore with just what site links use. Tests only. */
type Doc = Record<string, unknown>;

/** A field by its path, such as "subject.id". */
const fieldOf = (doc: Doc, path: string) => path.split(".").reduce<unknown>(
  (value, key) => (value as Doc | undefined)?.[key], doc);

class Ref {
  constructor(readonly db: LinkTestDb, readonly path: string) {}
  get id() {
    return this.path.split("/").at(-1)!;
  }
  collection(name: string) {
    return new Collection(this.db, `${this.path}/${name}`);
  }
  async get() {
    const data = this.db.docs.get(this.path);
    return {id: this.id, exists: data !== undefined, data: () => data};
  }
}

class Collection {
  constructor(readonly db: LinkTestDb, readonly path: string,
    private readonly match: Array<[string, unknown]> = [],
    private readonly cap = Infinity) {}
  doc(id: string) {
    return new Ref(this.db, `${this.path}/${id}`);
  }
  where(field: string, _op: "==", value: unknown) {
    return new Collection(this.db, this.path,
      [...this.match, [field, value]], this.cap);
  }
  limit(cap: number) {
    return new Collection(this.db, this.path, this.match, cap);
  }
  async get() {
    const docs = [...this.db.docs.entries()]
      .filter(([key, doc]) => key.startsWith(`${this.path}/`) &&
        !key.slice(this.path.length + 1).includes("/") &&
        this.match.every(([field, value]) => fieldOf(doc, field) === value))
      .slice(0, this.cap)
      .map(([key, doc]) => ({id: key.split("/").at(-1)!, data: () => doc,
        ref: new Ref(this.db, key)}));
    return {docs};
  }
}

class Tx {
  readonly writes: Array<() => void> = [];
  constructor(private readonly db: LinkTestDb) {}
  async get(ref: Ref | Collection) {
    // As Firestore does, refuse a read after a write.
    if (this.writes.length > 0) throw new Error("Read after write");
    return ref.get();
  }
  create(ref: Ref, value: Doc) {
    if (this.db.docs.has(ref.path)) throw new Error(`Exists: ${ref.path}`);
    this.writes.push(() => this.db.docs.set(ref.path, value));
  }
  delete(ref: Ref) {
    this.writes.push(() => this.db.docs.delete(ref.path));
  }
  /** A replacement, or a merge with increments applied to the stored value. */
  set(ref: Ref, patch: Doc, options?: {merge: true}) {
    if (!options) {
      this.writes.push(() => this.db.docs.set(ref.path, patch));
      return;
    }
    this.writes.push(() => {
      const before = this.db.docs.get(ref.path) ?? {};
      this.db.docs.set(ref.path, {...before, ...Object.fromEntries(
        Object.entries(patch).map(([key, value]) => {
          const by = (value as {operand?: unknown} | null)?.operand;
          return [key, typeof by === "number" ?
            Number(before[key] ?? 0) + by : value];
        }))});
    });
  }
  update(ref: Ref, patch: Doc) {
    this.writes.push(() => this.db.docs.set(ref.path,
      {...this.db.docs.get(ref.path), ...patch}));
  }
}

export class LinkTestDb {
  readonly docs = new Map<string, Doc>();
  collection(name: string) {
    return new Collection(this, name);
  }
  async runTransaction<T>(run: (tx: Tx) => Promise<T>): Promise<T> {
    const tx = new Tx(this);
    const result = await run(tx);
    for (const write of tx.writes) write();
    return result;
  }
  /** The same database under Firestore's own type. */
  get firestore() {
    return this as unknown as FirebaseFirestore.Firestore;
  }
  /** Documents directly in a collection or subcollection of this name. */
  under(name: string): Doc[] {
    return [...this.docs.entries()]
      .filter(([key]) => key.split("/").at(-2) === name)
      .map(([, doc]) => doc);
  }
}
