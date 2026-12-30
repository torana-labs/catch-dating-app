/**
 * Photo moderation via Google Cloud Vision SafeSearch.
 *
 * Triggered automatically on every Storage object finalize event. Downloads
 * the uploaded image bytes, events SafeSearch detection, and takes one of
 * three actions:
 *
 *   **Allow** — No adult/violent/racy content detected. The upload proceeds
 *   normally; no moderation doc is written.
 *
 *   **Flag (likely)** — Elevated but not certain detection. The image is
 *   left in place and a `moderationFlags` doc is written with status
 *   `"pending"` for human review.
 *
 *   **Block (very likely)** — High-confidence detection of explicit or
 *   violent content. The image is deleted from Storage, a moderation flag
 *   is written with status `"pending"`, and (for profile photos) the
 *   photo object is removed from the user's `profilePhotos` array.
 *
 * ## Storage paths moderated
 *
 *   - `users/{uid}/photos/{fileName}` — profile photos
 *   - `users/{uid}/hostedMedia/{fileName}` — legacy hosted club/event media
 *   - `organizers/{organizerId}/photos/{fileName}` — organizer gallery photos
 *   - `organizers/{organizerId}/logo/{fileName}` — organizer logos
 *   - `clubs/{organizerId}/photos/{fileName}` — club gallery photos
 *   - `clubs/{organizerId}/logo/{fileName}` — club logos
 *   - `events/{eventId}/photos/{fileName}` — event photos
 *   - `matches/{matchId}/images/{messageId}` — chat images
 *
 * ## Costs
 *
 * Cloud Vision SafeSearch pricing (as of 2026):
 *   - First 1000 units / month: free
 *   - 1001–5M units / month: $1.50 per 1000
 *   Each image analysed = 1 unit.
 */

import {onObjectFinalized} from "firebase-functions/v2/storage";
import * as logger from "firebase-functions/logger";
import * as admin from "firebase-admin";
import type {
  ModerationFlagDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {isModeratedPhotoPath} from "./moderatedPhotoPath";
import {screenPhoto} from "./photoScreening";
import {shouldRetryPhotoModeration} from "./moderatePhotoRetry";
import {removeBlockedProfilePhoto} from
  "../../profiles/profilePhotoRemoval";

// ── Helpers ────────────────────────────────────────────────────────────────

/**
 * Extracts uid from a `users/{uid}/photos/...` Storage path.
 * @param {string} filePath The Storage object path.
 * @return {string|null} The uid, or null if not a user photo path.
 */
function uidFromPath(filePath: string): string | null {
  const parts = filePath.split("/");
  if (parts[0] === "users" && parts[1]) return parts[1];
  return null;
}

/**
 * Derives the generated thumbnail path for a source profile photo path.
 * @param {string} filePath Source profile photo Storage path.
 * @return {string | null} Thumbnail path, or null for non-profile paths.
 */
function thumbnailPathForProfilePhoto(filePath: string): string | null {
  const parts = filePath.split("/");
  if (parts.length !== 4 || parts[0] !== "users" || parts[2] !== "photos") {
    return null;
  }
  const sourceName = parts[3].replace(/\.[^.]+$/, "");
  return `users/${parts[1]}/photoThumbnails/${sourceName}.jpg`;
}

// ── Handler ────────────────────────────────────────────────────────────────

/**
 * Storage finalize handler that events SafeSearch on every uploaded image.
 *
 * When a photo is blocked (VERY_LIKELY explicit/violent), this handler
 * deletes the Storage object and removes the grouped photo record so the
 * client does not show a broken reference.
 */
export const moderatePhotoOnUpload = onObjectFinalized(
  {retry: true},
  async (event) => {
    const filePath = event.data.name;
    if (!filePath) return;

    // Profile and chat classification also controls the moderation flag source.
    const isProfilePhoto = filePath.startsWith("users/") &&
      filePath.includes("/photos/");
    const isChatImage = filePath.startsWith("matches/");

    if (!isModeratedPhotoPath(filePath)) return;

    const bucket = admin.storage().bucket(event.data.bucket);
    const file = bucket.file(filePath);

    try {
      const [exists] = await file.exists();
      if (!exists) return;

      // Download just enough bytes for SafeSearch (the Vision API
      // accepts up to 20 MB; Storage limit is 8 MB for our rules).
      const [buffer] = await file.download();

      const {severity, results} = await screenPhoto(buffer);
      if (severity === "allow") return;

      // ── Build moderation flag ──────────────────────────────────────────

      const flagData = {
        targetUserId: uidFromPath(filePath) ?? "unknown",
        flagType: "explicit_photo" as const,
        source: (
          isProfilePhoto ? "profile_photo" :
            isChatImage ? "chat_message" : "organizer_image"
        ) as ModerationFlagDocument["source"],
        status: "pending" as const,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        contextId: filePath,
        safeSearchResults: results,
      };

      // Deterministic id keyed on the uploaded object path so retries of this
      // at-least-once Storage trigger don't create duplicate moderation flags.
      const flagId = `photo_${filePath.replace(/[^A-Za-z0-9_-]/g, "_")}`;
      const flagRef = admin.firestore()
        .collection("moderationFlags")
        .doc(flagId);
      try {
        await flagRef.create(flagData);
      } catch (error) {
        // ALREADY_EXISTS (gRPC code 6) means a prior retried delivery already
        // flagged this object — continue idempotently.
        if ((error as {code?: number} | null)?.code !== 6) {
          throw error;
        }
      }

      // ── Block: delete the photo ────────────────────────────────────────

      if (severity === "block") {
        const thumbnailPath = thumbnailPathForProfilePhoto(filePath);
        await Promise.all([
          file.delete(),
          ...(thumbnailPath ?
            [bucket.file(thumbnailPath).delete({ignoreNotFound: true})] :
            []),
        ]);

        // Remove the grouped profile photo if it's a profile photo.
        if (isProfilePhoto) {
          const uid = uidFromPath(filePath);
          if (uid) {
            await removeBlockedProfilePhoto(admin.firestore(), uid, filePath);
          }
        }

        logger.info(
          `[moderation] BLOCKED photo ${filePath} → flag ${flagRef.id}`
        );
      } else {
        logger.info(
          `[moderation] FLAGGED photo ${filePath} → flag ${flagRef.id}`
        );
      }
    } catch (err) {
      // The upload itself already succeeded; a failure here only delays
      // screening. Retry while the upload is recent, then give up loudly.
      if (shouldRetryPhotoModeration(event.time, Date.now())) throw err;
      logger.error(
        `[moderation] SafeSearch failed for ${filePath} after an hour of ` +
          "retries; the photo was not screened:",
        err
      );
    }
  }
);
