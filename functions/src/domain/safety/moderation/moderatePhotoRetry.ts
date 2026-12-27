// The retry rule for the photo moderation trigger, apart from the trigger so
// it loads without a Storage bucket.

/**
 * How long a failed SafeSearch keeps retrying. The handler is idempotent (a
 * deterministic flag id, and a deleted object stops the next run), so a
 * transient Vision or Storage error retries; past this window it is logged
 * at ERROR and dropped, so the photo stays unscreened only after an hour of
 * failures and the error alert says so.
 */
export const PHOTO_MODERATION_RETRY_WINDOW_MS = 60 * 60 * 1000;

/**
 * Whether a failed moderation run should be rethrown so Eventarc retries:
 * true while the upload event is inside the window, and when its time is
 * unknown.
 * @param {string | undefined} eventTime CloudEvent time of the upload.
 * @param {number} nowMillis Clock.
 * @return {boolean} Rethrow.
 */
export function shouldRetryPhotoModeration(eventTime: string | undefined,
  nowMillis: number): boolean {
  const written = eventTime ? Date.parse(eventTime) : NaN;
  if (!Number.isFinite(written)) return true;
  return nowMillis - written <= PHOTO_MODERATION_RETRY_WINDOW_MS;
}
