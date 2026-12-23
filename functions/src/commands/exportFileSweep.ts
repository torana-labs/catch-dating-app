import * as admin from "firebase-admin";

// Export files are copies of guest data, with phone numbers and emails. Their
// links end within minutes and a form export's record after a day, but the
// file itself stays until something deletes it: the daily commands sweep
// (workspaceExpiry.ts) does, once it is a day old. The data it was made from
// is untouched, and a new export makes a new file.

export const EXPORT_FOLDERS = ["agent-exports/", "organizer-form-exports/"];
const KEEP_MS = 24 * 60 * 60 * 1000;
const PAGE = 500;

interface StoredFile {
  metadata: {timeCreated?: string};
  delete(options: {ignoreNotFound: boolean}): Promise<unknown>;
}

export interface ExportSweepDeps {
  now: () => Date;
  /** One page of a folder's files, and the token of the next. */
  files: (prefix: string, pageToken?: string) =>
    Promise<{files: StoredFile[]; next?: string}>;
}

const defaultDeps: ExportSweepDeps = {
  now: () => new Date(),
  files: async (prefix, pageToken) => {
    const [files, next] = await admin.storage().bucket().getFiles(
      {prefix, maxResults: PAGE, autoPaginate: false, pageToken});
    return {files,
      next: (next as {pageToken?: string} | null)?.pageToken};
  },
};

/** Deletes every export file older than a day. */
export async function deleteOldExportFiles(
  deps: ExportSweepDeps = defaultDeps): Promise<number> {
  const before = deps.now().getTime() - KEEP_MS;
  let deleted = 0;
  for (const prefix of EXPORT_FOLDERS) {
    let pageToken: string | undefined;
    do {
      const page = await deps.files(prefix, pageToken);
      for (const file of page.files) {
        // A file whose age is unknown is kept.
        const made = Date.parse(file.metadata.timeCreated ?? "");
        if (!(made <= before)) continue;
        await file.delete({ignoreNotFound: true});
        deleted += 1;
      }
      pageToken = page.next;
    } while (pageToken);
  }
  return deleted;
}
