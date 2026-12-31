# Private sales demo server boundary

The exports in `callables.ts` are registered in `functions/src/index.ts`, with
server-only Firestore rules, collection ownership, generated contracts and a
private `/demo/:invitationId` website route. The Admin host workspace provides
blueprint review and invitation management. This is source integration; no live
demo has been issued or activated by this source change.

`getSalesDemoPreview({invitationId})` returns only a reviewed preview,
`interactiveAvailable`, expiry, and a server-owned simulation notice. It is an
anonymous, read-only callable. A page fetch or unfurl creates no session,
activity, budget use, or opened counter. The opaque invitation ID can appear in
a private URL because it reveals only that minimal approved projection. App
Check is required even though Firebase Auth is not.

`startSalesDemo({invitationId,grantToken,requestId})`,
`getSalesDemoSession({sessionId,grantToken})`, and
`advanceSalesDemo({sessionId,grantToken,requestId,expectedRevision,action,choice?})`
require Firebase Auth and App Check. The server verifies the current Auth user
and the verified token email or phone claim against the invitation's keyed
contact digest. A missing binding makes an invitation preview-only. A contact
entered in a form, a client boolean, or organizer membership is never accepted
as proof. If a person's verified endpoint is unavailable or outdated, an
operator must verify and issue a new bound invitation; the trial cannot repair
or claim their organizer account. Every owner and prospect operation, including
reads and exact receipt replay, compares the token's `auth_time` to the current
Auth user's `tokensValidAfterTime`; revoked Firebase sessions fail closed.

The grant token is returned to the Admin Owner on invitation issuance and exact
same-key replay. Store it only as a digest in Firestore. A website may read it
from a URL fragment, remove that fragment from browser history immediately,
keep it only in memory, and supply it in callable request bodies. Never place
it in a query string, localStorage, analytics, receipt, or log. The dedicated
Secret Manager secret `SALES_DEMO_GRANT_KEY` must contain at least 32 random
bytes encoded as base64url. There is no test or production fallback. Rotating
this key invalidates existing grants and contact digests; issuance replay then
fails clearly so an owner can issue a new invitation. Revoke an invitation to
stop all future trial mutations without rotating every grant.

An Admin Owner can save, review, withdraw, and read a blueprint; issue, revoke,
and read an invitation. Each management mutation uses a stable request ID and
expected revision, writes one immutable receipt and audit event atomically,
and rechecks current owner claims even on replay. Editing a reviewed blueprint
creates a new draft revision and invalidates old invitations. A trusted
server-owned `salesDemoCapabilities/synthetic_forms_v1` document must be
present, enabled, and carry current capability and evidence revisions from the
product capability owner. Blueprint
save/review/issue, preview, start, and every trial action recheck that current
gate. Absence or a changed capability or evidence revision fails closed. No
browser field can enable it.

Sessions are limited to one active session per invitation and at most three
sessions for the invitation's lifetime. Start transactions permit at most 12
distinct start/resume request IDs per invitation and six per minute; exact
same-key retries read their receipt before those ceilings and create no new
state. Start and actions use transactional idempotency receipts. Session actions
permit only synthetic application review,
reply preparation, guest admission, and assistance request. The invented
applicant (`sampleApplicant.ts`) answers two or three of the host's own form
questions when their form was read, never one about the person's private life,
and three fixed questions otherwise. The applicant has no email, phone, user ID, production guest ID, payment, or outbox
reference. This is a separate Forms practice adapter: the existing rehearsal
engine's pure attendance and Room reducers do not represent application review
or reply preparation, and its manager handlers can stamp production rehearsal
milestones. No rehearsal handler is called here. The recorded form capability
and field mapping reviews distinguish exact support, manual adaptation,
retained tools, and unsupported logic; the demo does not import a real form.

The scheduled `expireSalesDemos` export deletes expired synthetic sessions and
their trial receipts in bounded batches. Blueprints and issuance audit remain
for review. The private `salesDemo*` collections, including setup receipts, are server-only,
with explicit client SDK deny rules and ownership catalog registration. Deployment still requires current
capability review, the secret, App Check and verified-contact acceptance.
Trial actions never publish, message, charge, grant organizer authority or copy
sample answers into production. Confirmed starts and completion receipts project
private Sales activity through `salesActivity.ts`; a preview fetch does not.

After completion, `getSalesDemoSetup` returns the current reviewed setup plan.
A supported template can be prepared through `prepareSalesDemoFormDraft` only
with a current grant, a claimed or verified canonical organizer, current Forms
manager authority and the exact reviewed setup hash. The Forms owner creates
one private draft and the Sales setup receipt in the same transaction. Exact
retries return that draft without overwriting later edits. Unsupported or manual
plans return explicit review requirements. Publishing and real guest data remain
separate product actions.

A setup plan can instead carry the organizer's own form (`mode: "imported"`),
as a reader saw it, in the answer shape of the Forms AI reader
(`domain/forms/formImport/aiForm.ts`). Saving runs it through that reader's own parser,
`materializeImportedForm` and `validateOrganizerFormDefinition`, and refuses it
if any question would be dropped or the draft would not be valid; review and
preparation check it again. Preparation builds it on the blank template through
the same Forms creator, so the host gets a private draft to check, with branching
flagged for them to rebuild. Nothing reads a page here: whoever saves the plan
read the form.

Once the invited contact is verified, the preview also carries `ready`: the
organizer's own profile fields and the questions the setup plan will prepare,
read inside the same transaction as the grant check. Before verification
`ready` is always null. The `skipSample` action ends a session's sample at
once (completed, review still pending), so a host can go straight to setup;
the same claim and draft rules apply after it.

A pitch never reaches the public listing, and a takedown reaches the pitch.
No demo code writes `publicPage` or the events collections, and listing
approval never reads a blueprint (`rules.test.ts` checks the source). When a
listing request's suspend step takes an organizer page down, the same
transaction runs `prepareSalesTakedown` (`takedown.ts`): the Sales account is
suppressed with a decision record, every live blueprint is withdrawn and every
live pitch link revoked. A page that is off the site by any other route also
closes its demos, because each demo read checks it. The organizer takedown
tool (`tool/data/organizer_takedown.mjs`) deletes blueprints with the
organizer, and pitch links and sample sessions with their blueprint.
