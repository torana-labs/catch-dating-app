import {onDocumentWritten} from "firebase-functions/v2/firestore";
import {enqueueApprovalForChoices} from
  "../../../domain/messaging/approvalNotifications/work";
import {enqueueEventContactPermissionWork} from
  "../../../domain/live/eventSuccess/operations/eventContactPermissionWork";
import {
  type AttendeeProjectionDeps,
  audienceProjectionDefaultDeps,
  projectContactPermissionWrite,
  fileEventAttendee,
} from "../../../domain/audience/organizerAudienceProjection";
import {organizerContactIdentityKey} from "../../../domain/audience/organizerAudienceSecrets";
import {formAdmissionContactId} from "../../../domain/forms/organizerFormAdmissionIdentity";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventAttendeeDocument} from
  "../../../platform/generated/validators/eventAttendeeDocument";

export const attendeeProjectionDeps: AttendeeProjectionDeps = {
  ...audienceProjectionDefaultDeps,
  admissionContactId: formAdmissionContactId,
};

// Retried: many roster rows for one organizer written together (a roster
// import, a copy-forward) contend on the organizer's audience documents, and
// an aborted transaction would otherwise drop that row's contact edge. Each
// run is idempotent: receipts are keyed by the event id and a stale write is
// ignored by sourceUpdatedAt.
//
// Accepted payload trust (#2472): the contact's name and phone come from the
// attendee `after` rather than a re-read, but the projecting transaction
// re-reads the edge and refuses any `after` older than its sourceUpdatedAt,
// and a removal re-reads the attendee. So an older delivery that lands after
// a newer one writes nothing, and one that lands first is overwritten by the
// newer one when it runs; the same fence as the shared sourceVersion guard,
// keyed on the attendee's own updatedAt.
export const onEventAttendeeAudienceProjected = onDocumentWritten(
  {
    document: "eventAttendees/{attendeeId}",
    secrets: [organizerContactIdentityKey],
    retry: true,
  },
  async (event) => {
    await fileEventAttendee(
      event.params.attendeeId,
      readRecordIfAny(event.data?.before,
        validateEventAttendeeDocument),
      readRecordIfAny(event.data?.after,
        validateEventAttendeeDocument),
      event.id,
      attendeeProjectionDeps
    );
  }
);

// Retried: the status is re-read from the contact permission in each
// contact's transaction, stale events write nothing, and rebuild receipts
// are keyed by the event id, so a rerun is idempotent. It replaced
// onOrganizerCommunicationPreferenceAudienceProjected (issue #2460): a new
// name, so the deploy deletes the old trigger and creates this one rather
// than patching a live trigger's document filter.
//
// Event documents (event_{eventId}, issue #2494) never reach an audience.
// Their channel grants wake live work and their approval-notification
// choices enqueue approval notifications, which onAssistancePermissionChanged
// and onEventApprovalNotificationPreference did before; both are idempotent
// per trigger event, so a retry is safe.
export const onContactPermissionAudienceProjected =
  onDocumentWritten(
    {document: "users/{uid}/contactPermissions/{senderKey}", retry: true,
      timeoutSeconds: 120},
    async (event) => {
      await projectContactPermissionWrite({
        uid: event.params.uid,
        senderKey: event.params.senderKey,
        triggerEventId: event.id,
        occurredAt: Date.parse(event.time),
        before: event.data?.before,
        after: event.data?.after,
      }, {
        enqueueLiveWork: enqueueEventContactPermissionWork,
        enqueueApproval: enqueueApprovalForChoices,
      });
    }
  );
