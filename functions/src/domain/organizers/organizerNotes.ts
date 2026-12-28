import {createHash} from "node:crypto";
import {HttpsError} from "firebase-functions/v2/https";
import type {OrganizerDocument} from "../../platform/generated/firestoreAdminTypes";
import type {
  OrganizerPublicPageDocument,
} from "../../platform/generated/organizerPublicPageDocument";
import type {
  OrganizerOwnerViewCallableResponse,
} from "../../platform/generated/organizerOwnerViewCallableResponse";
import {BRAND} from "../../platform/generated/brand";
import {moderateText} from "../safety/moderation/textFilter";
import {operatorWordingIn} from "./organizerPublicContent";

/**
 * Notes on the organizer page: a few short lines the organizer's team writes,
 * shown at once. The team adds, pins and removes them through
 * manageOrganizerOwnerPage; staff take one off through
 * adminUpdateOrganizerDetails. Text is checked before it is stored, and only
 * the contract's fields reach the page.
 */
export type StoredOrganizerNote = NonNullable<
  OrganizerDocument["publicNotes"]
>[number];
export type PageOrganizerNote = NonNullable<
  OrganizerPublicPageDocument["notes"]
>[number];
export type OrganizerNoteView = NonNullable<
  OrganizerOwnerViewCallableResponse["notes"]
>[number];

const maxNotes = 5;

/** The id one request's note always gets, so a retry finds the same note. */
export function organizerNoteId(requestId: string): string {
  return `note-${createHash("sha256").update(requestId).digest("hex")
    .slice(0, 24)}`;
}

/**
 * The notes with a new one first. A retried request changes nothing.
 * @param {unknown} raw organizers/{id}.publicNotes.
 * @param {object} note The request, its trimmed text, time and pin.
 * @return {object} The notes to store, and whether this was a retry.
 */
export function withOrganizerNote(raw: unknown, note: {
  requestId: string;
  text: string;
  pinned: boolean;
  createdAt: StoredOrganizerNote["createdAt"];
}): {notes: StoredOrganizerNote[]; replay: boolean} {
  const notes = storedNotes(raw);
  const id = organizerNoteId(note.requestId);
  if (notes.some((item) => item.id === id)) return {notes, replay: true};
  if (!note.text) {
    throw new HttpsError("invalid-argument", "Write the note first.");
  }
  if (moderateText(note.text).action !== "allow") {
    throw new HttpsError("invalid-argument",
      "This note can't go on the page. Change the wording and try again.");
  }
  const wording = operatorWordingIn(note.text);
  if (wording) {
    throw new HttpsError("failed-precondition",
      `The note describes ${BRAND.name}'s own workflow ("${wording}"). ` +
      "Write it for visitors.");
  }
  if (notes.length >= maxNotes) {
    throw new HttpsError("failed-precondition",
      `The page holds ${maxNotes} notes. Remove one first.`);
  }
  return {replay: false, notes: [
    {id, text: note.text, pinned: note.pinned, createdAt: note.createdAt},
    ...note.pinned ? notes.map((item) => ({...item, pinned: false})) : notes,
  ]};
}

/** The notes with one pinned, and no other, or with that one unpinned. */
export function withPinnedOrganizerNote(raw: unknown, noteId: string,
  pinned: boolean): StoredOrganizerNote[] {
  const notes = storedNotes(raw);
  if (!notes.some((note) => note.id === noteId)) throw noteGone();
  return notes.map((note) => note.id === noteId ? {...note, pinned} :
    pinned ? {...note, pinned: false} : note);
}

/** The notes without these. One that is already gone is not an error. */
export function withoutOrganizerNotes(raw: unknown,
  noteIds: readonly string[]): StoredOrganizerNote[] {
  return storedNotes(raw).filter((note) => !noteIds.includes(note.id));
}

/** The page's notes: the pinned one first, then the newest. */
export function pageOrganizerNotes(raw: unknown): PageOrganizerNote[] {
  const notes = storedNotes(raw).map(({id, text, pinned, createdAt}) =>
    ({id, text, pinned, createdAt}))
    .sort((a, b) => millisOf(b.createdAt) - millisOf(a.createdAt));
  return [...notes.filter((note) => note.pinned),
    ...notes.filter((note) => !note.pinned)] as unknown as
      PageOrganizerNote[];
}

/** The same notes with ISO times, for the owner view and Admin. */
export function organizerNoteViews(raw: unknown): OrganizerNoteView[] {
  return pageOrganizerNotes(raw).map((note) => ({...note,
    createdAt: new Date(millisOf(note.createdAt)).toISOString()}));
}

const noteGone = () => new HttpsError("not-found",
  "That note is no longer on the page.");

function storedNotes(raw: unknown): StoredOrganizerNote[] {
  return Array.isArray(raw) ? raw.filter(isStoredNote) : [];
}

function isStoredNote(value: unknown): value is StoredOrganizerNote {
  if (!value || typeof value !== "object") return false;
  const note = value as Partial<StoredOrganizerNote>;
  return typeof note.id === "string" && typeof note.text === "string" &&
    typeof note.pinned === "boolean" &&
    Number.isFinite(millisOf(note.createdAt));
}

function millisOf(value: unknown): number {
  if (!value || typeof value !== "object") return Number.NaN;
  const time = value as {toMillis?: () => number; _seconds?: number;
    seconds?: number};
  if (typeof time.toMillis === "function") return time.toMillis();
  const seconds = time._seconds ?? time.seconds;
  return typeof seconds === "number" ? seconds * 1000 : Number.NaN;
}
