import assert from "node:assert/strict";
import test from "node:test";
import {FakeFirestore} from "../../../platform/testing/programFirestore";
import {resolveMomentRecipients} from "./momentDocuments";
import type {MomentDefinition} from "./momentModel";
import {seededRecord} from "../../../platform/testing/storedRecord";

type Guest = {id: string; householdId?: string; phone?: string;
  rsvp?: string; invited?: boolean};

const guests: Guest[] = [
  {id: "gSuresh", householdId: "hhMehta", phone: "+911"},
  {id: "gKavita", householdId: "hhMehta", phone: "+912"},
  {id: "gAarav", householdId: "hhMehta"}, // A child without a phone.
  {id: "gPriya", householdId: "hhNair"}, // Nobody there has a phone.
  {id: "gRhea", phone: "+913"}, // No household.
  {id: "gDeclined", phone: "+914", rsvp: "declined"},
  {id: "gPending", phone: "+915", rsvp: "pending"},
  {id: "gMaybe", phone: "+916", rsvp: "maybe"},
  {id: "gOut", phone: "+917", invited: false},
];

/** Who a "guests of one function" message would reach, by phone. */
async function reached(list: Guest[], options: {
  householdDedupe?: boolean; rsvp?: Array<"attending" | "maybe">} = {}) {
  const db = new FakeFirestore({});
  for (const guest of list) {
    db.setDoc(`programGuests/${guest.id}`, seededRecord(`programGuests/${guest.id}`, {
      programId: "prog", organizerId: "org-1", displayName: guest.id,
      householdId: guest.householdId ?? null, phoneE164: guest.phone ?? null,
    }));
    db.setDoc(`programFunctionGuests/${guest.id}`, seededRecord(`programFunctionGuests/${guest.id}`, {
      programId: "prog", organizerId: "org-1", functionId: "sangeet",
      guestId: guest.id, invited: guest.invited ?? true,
      rsvpStatus: guest.rsvp ?? "attending",
    }));
  }
  const moment = {
    momentId: "m-1", scope: {kind: "program", programId: "prog"},
    audience: {kind: "functionGuests", functionId: "sangeet",
      rsvp: options.rsvp ?? ["attending", "maybe"],
      householdDedupe: options.householdDedupe ?? true,
      travelTimeLead: false},
  } as unknown as MomentDefinition;
  const result = await resolveMomentRecipients(
    db as unknown as FirebaseFirestore.Firestore, moment,
    {} as Parameters<typeof resolveMomentRecipients>[2], 0);
  return {noPhone: result.suppressedNoEndpoint,
    keys: result.recipients.map((row) => row.recipientKey),
    phones: result.recipients.map((row) =>
      row.endpoint.kind === "phone" ? row.endpoint.e164 : null)};
}

test("one message per household, to a member who has a phone", async () => {
  const result = await reached(guests);
  assert.deepEqual(result.keys,
    ["guest:gMaybe", "guest:gRhea", "household:hhMehta"]);
  assert.ok(["+911", "+912"].includes(String(result.phones[2])));
  assert.equal(result.noPhone, 1);
});

test("a household's phone is found when its first member has none",
  async () => {
    const result = await reached([
      {id: "gAarav", householdId: "hhMehta"},
      {id: "gKavita", householdId: "hhMehta", phone: "+912"},
    ]);
    assert.deepEqual(result, {noPhone: 0, keys: ["household:hhMehta"],
      phones: ["+912"]});
  });

test("a household where nobody has a phone counts once", async () => {
  assert.deepEqual(await reached([
    {id: "g1", householdId: "hh"}, {id: "g2", householdId: "hh"},
    {id: "g3", householdId: "hh2"},
  ]), {noPhone: 2, keys: [], phones: []});
});

test("without household grouping every guest with a phone is reached",
  async () => {
    const result = await reached(guests, {householdDedupe: false});
    assert.deepEqual([...result.keys].sort(),
      ["guest:gKavita", "guest:gMaybe", "guest:gRhea", "guest:gSuresh"]);
    assert.equal(result.noPhone, 2);
  });

test("the answer filter and the invitation both hold", async () => {
  const result = await reached(guests, {rsvp: ["attending"]});
  assert.deepEqual(result.keys, ["guest:gRhea", "household:hhMehta"]);
});
