// Firestore rules: what the owner lets each host read, and the reduced copies
// that stand in for guest records a host may not read whole. Shared fixtures
// and the emulator lifecycle live in rulesHarness.cjs.
const fs = require("node:fs");
const path = require("node:path");
const {
  assert,
  assertFails,
  assertSucceeds,
  authedDb,
  collection,
  describe,
  doc,
  getDoc,
  getDocs,
  it,
  organizer,
  query,
  setDoc,
  useRulesEnvironment,
  where,
} = require("./rulesHarness.cjs");
const {writeOrganizerWithAccess} = require("./organizerAccessGrantFixture.cjs");
const permissionDocument = require(
  "../../../contracts/shared/organizer_permissions.schema.json");

const firestoreRules = fs.readFileSync(
  path.resolve(__dirname, "../../../firestore.rules"), "utf8");
const everything = permissionDocument.definitions.permissions.items.enum;
const before = permissionDocument["x-before-permissions"];
const reduced = (level, name) => `hostReducedCopies/${level}/${name}`;

describe("what each host may read", () => {
  let testEnv;
  useRulesEnvironment((env) => {
    testEnv = env;
  });

  /** An organizer whose host-1 owns it, one event and one of each record. */
  async function seed(hosts, collections) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await writeOrganizerWithAccess(db, "org", organizer({
        ownerUserId: "host-1", status: "active", archived: false,
        hostUserIds: ["host-1", ...Object.keys(hosts)],
        hostPermissions: hosts,
      }));
      await setDoc(doc(db, "events", "event"), {organizerId: "org",
        publicationState: "published"});
      for (const name of collections) {
        await setDoc(doc(db, name, "record"),
          {organizerId: "org", eventId: "event"});
      }
    });
  }
  /** Leaves a host's access document as it was before permissions. */
  async function unname(uid) {
    await testEnv.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      const ref = doc(db, "accessGrants", `organizer__org__${uid}`);
      const grant = (await getDoc(ref)).data();
      await setDoc(ref, {...grant, reach: {}});
    });
  }
  const get = (uid, name) => getDoc(doc(authedDb(uid), name, "record"));
  const list = (uid, name) => getDocs(query(collection(authedDb(uid), name),
    where("organizerId", "==", "org")));
  const listGuests = (uid, name) => getDocs(query(
    collection(authedDb(uid), name), where("eventId", "==", "event")));

  it("the rules count an unnamed document as the contract does", () => {
    const written = /'organizerPermissions',\s*\[([^\]]*)\]\)/u
      .exec(firestoreRules)?.[1].match(/\w+/gu);
    assert.deepEqual(written, before);
  });

  it("every need in the rules is a permission", () => {
    // Each call's text, up to its closing bracket, ends in its needs.
    const callText = (from) => {
      let depth = 1;
      let end = from;
      for (; depth > 0 && end < firestoreRules.length; end += 1) {
        if (firestoreRules[end] === "(") depth += 1;
        if (firestoreRules[end] === ")") depth -= 1;
      }
      return firestoreRules.slice(from, end - 1);
    };
    const named = [...firestoreRules.matchAll(/(?:Can|ReadsWhole)\(/gu)]
      .map((match) => callText(match.index + match[0].length).trim())
      .filter((call) => call.endsWith("]"))
      .flatMap((call) => call.slice(call.lastIndexOf("[")).match(/\w+/gu));
    assert.ok(named.length > 80, `${named.length} needs found`);
    for (const need of named) assert.ok(everything.includes(need), need);
  });

  it("a guest's record goes whole only to hosts with contacts and sales",
    async () => {
      const guests = "eventAttendees";
      const noMoney = reduced("withoutMoney", guests);
      const names = reduced("namesOnly", guests);
      await seed({both: ["guests", "contacts", "sales"],
        contacts: ["guests", "contacts"], door: ["door"], page: ["page"]},
      [guests, noMoney, names]);
      const allowed = {[guests]: ["host-1", "both"],
        [noMoney]: ["host-1", "both", "contacts"],
        [names]: ["host-1", "both", "contacts", "door"]};
      for (const [name, readers] of Object.entries(allowed)) {
        for (const uid of ["host-1", "both", "contacts", "door", "page",
          "stranger"]) {
          const check = readers.includes(uid) ? assertSucceeds : assertFails;
          await check(get(uid, name));
          await check(listGuests(uid, name));
        }
      }
    });

  it("people and answers go whole to hosts with contacts, names to the rest",
    async () => {
      for (const name of ["hostContactSummaries", "hostResponseSummaries"]) {
        const names = reduced("namesOnly", name);
        await seed({contacts: ["guests", "contacts"], guests: ["guests"],
          door: ["door"]}, [name, names]);
        await assertSucceeds(list("contacts", name));
        await assertFails(list("guests", name));
        await assertFails(get("guests", name));
        await assertSucceeds(list("guests", names));
        await assertFails(list("door", names));
      }
    });

  it("a person's page, an application and an event's setup fall to a copy",
    async () => {
      const cases = [
        ["hostContactDetailViews", "withoutMoney", ["guests", "sales"],
          ["guests"]],
        ["hostApplicationDetailViews", "namesOnly", ["guests", "contacts"],
          ["guests"]],
        ["hostEventSetupViews", "withoutMoney", ["events", "sales"],
          ["events"]],
      ];
      for (const [name, level, whole, some] of cases) {
        const copy = reduced(level, name);
        await seed({whole, some, page: ["page"]}, [name, copy]);
        await assertSucceeds(get("whole", name));
        await assertFails(get("some", name));
        await assertSucceeds(get("some", copy));
        await assertFails(get("page", copy));
        await assertSucceeds(getDoc(doc(authedDb("page"), copy, "missing")));
      }
    });

  it("a copy at a level the server never writes is refused", async () => {
    const name = reduced("withoutMoney", "hostContactSummaries");
    await seed({guests: ["guests"]}, [name]);
    await assertFails(get("guests", name));
  });

  it("a host whose document names nothing yet still reads whole records",
    async () => {
      const whole = ["eventAttendees", "hostContactSummaries",
        "hostContactDetailViews", "hostApplicationDetailViews"];
      await seed({older: before}, [...whole, "hostSaleViews",
        "organizerContactNotes"]);
      for (const name of whole) await assertFails(get("older", name));
      await unname("older");
      for (const name of whole) await assertSucceeds(get("older", name));
      await assertSucceeds(get("older", "organizerContactNotes"));
      await assertFails(get("older", "hostSaleViews"));
    });

  it("each area needs its own switch", async () => {
    const areas = {
      hostSaleViews: "sales", hostFormPaymentViews: "sales",
      organizerWhatsappMessages: "messages", hostSendSummaries: "messages",
      organizerManualSendTasks: "messages", organizerContactNotes: "guests",
      hostGroupDetails: "guests", hostEventCaseViews: "door",
      eventInviteLinks: "events", eventCloseOuts: "door",
    };
    for (const [name, need] of Object.entries(areas)) {
      await seed({one: [need],
        rest: everything.filter((item) => item !== need &&
          !(need === "door" && item === "events"))}, [name]);
      // Close-outs are kept under the event's id.
      const read = (uid) => name === "eventCloseOuts" ?
        getDoc(doc(authedDb(uid), name, "event")) : get(uid, name);
      await assertSucceeds(read("one"));
      await assertFails(read("rest"));
      await assertSucceeds(read("host-1"));
    }
  });

  it("a host with everything off still opens the team's basics", async () => {
    await seed({none: []}, ["hostDirectorySummaries", "hostEventSummaries",
      "organizerAttentionItems"]);
    await assertSucceeds(getDoc(doc(authedDb("none"), "organizers", "org")));
    await assertSucceeds(getDoc(doc(authedDb("none"), "events", "event")));
    await assertSucceeds(get("none", "hostEventSummaries"));
    await assertSucceeds(get("none", "organizerAttentionItems"));
    await assertFails(get("none", "eventBookings"));
  });

  it("the bills stay the owner's", async () => {
    await seed({all: everything}, ["hostOrganizerBillViews"]);
    await assertFails(get("all", "hostOrganizerBillViews"));
    await assertSucceeds(get("host-1", "hostOrganizerBillViews"));
  });
});
