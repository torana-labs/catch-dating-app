import type {FileMetadata} from "@google-cloud/storage";
import {fromOutside} from "../callables/outsideService";

/**
 * What Cloud Storage knows about a file someone was asked to upload, or null
 * when it isn't there yet. When Storage doesn't answer, the person is told so
 * and to try again, not that their upload is missing.
 * @param {object} file The file.
 * @return {Promise<FileMetadata|null>} Its metadata, or null.
 */
export async function uploadedFileMetadata(file: {
  getMetadata(): Promise<[FileMetadata, ...unknown[]]>;
}): Promise<FileMetadata | null> {
  return fromOutside("File storage", async () => {
    try {
      return (await file.getMetadata())[0];
    } catch (error) {
      if ((error as {code?: unknown}).code === 404) return null;
      throw error;
    }
  });
}
