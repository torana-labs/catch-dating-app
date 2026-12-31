---
doc_id: programme_assistant
owner: program_operations
status: active
---

# Programme assistant

The wedding assistant answers a guest's WhatsApp message to the wedding's
number from that household's own itinerary, and passes everything else to
the planner. Code: `functions/src/domain/programmes/assistant/`. The WhatsApp
threads, messages, settings document and reply service it uses belong to
the programme WhatsApp inbox (`functions/src/domain/programmes/programWhatsapp/`).

## How a message is handled

`handleProgramWhatsappInbound(event, deps)` runs for each inbound guest
message, called by `onProgramWhatsappInboundMessageCreated`. The inbox stores
times as integer millis (`serviceWindowExpiresAtMillis`, `createdAtMillis`);
the assistant reads those, and still accepts a timestamp. In order:

1. **The planner has taken the thread** (`handledBy: planner`): nothing
   happens. The run is recorded as skipped.
2. **The assistant is off**: the kill switch, a blank federation param or
   the programme's `enabled` setting. The thread turns `needsYou`. No alert is
   raised and nothing is sent, because the planner owns every message.
3. **The 24-hour window is closed**: no free text is allowed, so the
   message is passed on without a reply.
4. **A ticket**, or the yes or no to one, when the wedding reads tickets: see
   below.
5. **Refused before the model**: any other media, asking for a
   person, sounding distressed, gifts or money, or asking to change a
   booking.
6. **Budget**: the run reserves its upper bound on the programme's daily
   ledger. If it does not fit, the message is passed on.
7. **The model** (`claude-sonnet-5-5`, low effort, at most 1,200 output
   tokens) reads the fixed instructions, the household's fact pack and the
   last six thread messages. It returns an answer or a reason to pass the
   message on. An answer with a phone number, email or link that is not in
   the fact pack, or longer than 1,000 characters, is never sent.
8. **Answer**: sent through `sendProgramServiceReply({programId,
   householdId, text, author: "assistant", runId})`. That is the same
   reserved, fail-closed reply path a planner uses.

**Passed to you** means:

- the thread gets `state: needsYou` and `escalationReason`;
- a staff attention journal row (`organizerMomentSends`, `actionKind:
  staffAttention`, duty `communications`, urgent for distress) puts it on
  the live board, the staff attention feed and the organiser's Today list;
- a `programAlerts` row assigns that alert to the first escalation contact,
  or to the programme's manager when none is set;
- while the window is open, the guest gets a holding reply in their
  language: "I've passed this to your planner. They'll reply here today."
  (or within the hour, or within four hours, per `replyWithin`).

Every step is idempotent per run. A retried trigger finds its run and does
nothing twice. If an earlier attempt reserved budget and never settled, the
message is passed on rather than sent to the model again, because the guest
may already have an answer.

The holding reply goes out before the thread is marked, because sending any
reply marks a thread handled.

## Reading a ticket

Code: `assistant/tickets/`. The planner's "Read tickets into flights" setting
(`attachmentReads: tickets`) and `PROGRAM_TICKET_READING_ENABLED` must both be
on, as well as the assistant.

1. The guest sends a photo or PDF. The message keeps WhatsApp's id for the
   file, never the file.
2. The file is fetched with the wedding's own number, held in memory, and read
   once by the AI reader the try-it imports use: the same model, monthly cap
   (US$50), off switch and spend log. A household gets 10 reads a day. The
   file, the names on it and the booking reference are never stored, cached
   or logged.
3. The names are matched to the household, connections become one journey, and
   the guest is asked: "Arriving: 6E2041, BOM → DEL, lands Sat 16 Jan, 11:10
   am. For Neha Mehra. Is this right? Reply YES to save it, or NO if it's
   wrong."
4. Only a bare yes to that question saves the flight. It is saved as the
   guest's own reply page saves it, so it shows there and updates a journey the
   planner already entered. A guest with no hotel yet gets "Hotel to be
   confirmed".

A no goes to the planner. So does anything unclear: not a confirmed flight
ticket, an unreadable time, a name on nobody's invitation or on two, a date far
from the wedding, two ways to arrive, a journey that already left, or the
spending cap. A name that is not on the invitation is left out, and the guest
is told. Train and bus tickets go to the planner.

An unanswered question is forgotten after a week and is not chased. The guest
still shows as having no flight in the travel list.

**Before switching it on.** The published privacy line (`website-legal-ai-reading-2231`)
covers only a host's imports and says names are never sent. A ticket has names
on it, and with the setting on every photo a guest sends is read to find out
whether it is a ticket, ID photos included. The policy needs its own line first.
Proposed: "Tickets sent to a wedding's WhatsApp number. When a wedding planner
turns this on, photos and PDFs that guests send to the wedding's number are read
by Anthropic, our AI provider, to find flight details. The guest confirms the
flight before we save it. We don't keep the file or the other details on it."

## What it reads

The fact pack (`facts.ts`, read by `factsSource.ts`) holds only the
household that wrote in:

- the wedding's title, dates and time zone;
- each function a member is invited to: day, time, venue, dress code,
  guest-facing instructions and each member's own status;
- each member's RSVP;
- their hotel stays: hotel, address, room, check-in and check-out;
- their travel legs: flight, route, arrival, flight status, pickup point
  and its guest instructions, and where the car goes.

The fact pack never holds another household's guests, rooms or flights.
It also leaves out phone numbers, emails, staff notes, ID records and
anything from the CRM. The programme has no separate public notes field,
so the guest-facing function and pickup instructions serve that purpose.
"Try it" without a household reads programme-wide functions only.

## What it never does

The settings screen shows this fixed list (`NEVER_DOES` in `policy.ts`):

- Never changes anyone's replies, rooms or flights. It has no tools, and
  change requests are passed on.
- Never shares another guest's details. The fact pack holds none.
- Never guesses. If the answer is not in the itinerary, it asks you.
- Never promises anything on the planner's behalf. The holding reply says
  only that the message was passed on and when to expect a reply.

## Languages

It replies in the language the guest writes in when the programme offers
it: English, Hindi, Gujarati, Marathi or Tamil. The default is English and
Hindi. Devanagari text reads as Hindi unless only Marathi is offered.
Otherwise it replies in the programme's first language. Holding replies
are written out in English and Hindi. Other languages get English.

## Budget

`programAssistantSettings.dailyTokenBudget` caps the tokens a programme
spends per local day. The default is 200,000 and the maximum is 5,000,000.
Each run reserves an input estimate plus `max_tokens` on
`programAssistantBudgets/{programId}_{YYYY-MM-DD}` in the same transaction
that writes its intent, before any call. Afterwards the reservation settles
to the tokens actually used. A timeout counts the whole reservation,
because it may have been billed. Anthropic bills Catch per token.

`programAssistantRuns/{runId}` keeps one audit row per run: ids, the
SHA-256 of the exact request and of the fact pack, tokens, attempts, the
provider status, latency and the outcome. It never stores the guest's
text, the reply, names or phone numbers.

## Provider

The provider (`provider.ts`) calls `https://api.anthropic.com/v1/messages`
with `anthropic-version: 2023-06-01` and a 20-second timeout. On 429 or
5xx it retries once, honouring `retry-after` up to 5 seconds. Then it gives
up and the message is passed on. A timeout is never retried. A refusal or a
truncated reply is passed on too.

Catch holds no Anthropic API key. The provider authenticates with Anthropic Workload
Identity Federation:

1. It asks the metadata server for a Google ID token for the function's
   runtime service account, with audience `https://api.anthropic.com` and
   `format=full`.
2. It exchanges that token at `https://api.anthropic.com/v1/oauth/token`
   with the federation rule id and the organization id. A fresh ID token is
   minted for every exchange.
3. It sends the short-lived access token as `Authorization: Bearer` on the
   Messages call, with `anthropic-beta: oauth-2025-04-20`.

The access token is kept in memory until a minute before it expires. A
failed exchange is a provider error: the message is passed on and nothing is
billed. Errors name the step and the HTTP status, never the ID token or the
access token.

## Kill switch and operator steps

- `PROGRAM_ASSISTANT_ENABLED` (boolean, default false) is the kill switch
  for every programme.
- `PROGRAM_TICKET_READING_ENABLED` (boolean, default false) lets weddings
  read tickets. The release refuses it unless the assistant is on.
- `PROGRAM_ASSISTANT_FEDERATION_RULE_ID` (string) is this project's
  Anthropic federation rule, `fdrl_` followed by letters and digits. It
  differs per environment.
- `ANTHROPIC_ORGANIZATION_ID` (string) is the Anthropic organization UUID.
  It is the same in every environment.
- When either is blank the assistant stays off, and no deploy needs anything
  to exist. The materialiser rejects a malformed value, and it rejects
  `PROGRAM_ASSISTANT_ENABLED=true` unless both are set.
- Two identities call Anthropic. `onProgramWhatsappInboundMessageCreated`
  (live replies) runs as `catch-whatsapp-reader@<project>`, and
  `previewProgramAssistantReply` (Try it) runs as the default Functions
  runtime service account. The rule must accept both, or Try it fails while
  live replies work (or the other way round).
- To turn it on, the owner, in the Claude Console:
  1. creates a service account for the assistant (for example
     `catch-programme-assistant-dev`) and adds it to the workspace that
     should carry the usage;
  2. registers one Google issuer for the organization: issuer URL
     `https://accounts.google.com`, JWKS mode discovery;
  3. creates one federation rule per Firebase project. It targets that
     service account and is bound to that single workspace (a rule enabled
     for more than one workspace needs a `workspace_id` the provider does not
     send). It matches audience `https://api.anthropic.com` and the subject
     and `email` claims of the runtime identities. Find each identity's
     numeric unique id with `gcloud iam service-accounts describe <email>
     --format='value(uniqueId)'`. Because two identities call, use a CEL
     condition such as `claims.sub in ["<reader id>", "<runtime id>"] &&
     claims.email in ["<reader email>", "<runtime email>"]`; never a
     `subject_prefix` wildcard. Scope `workspace:inference`, token lifetime
     3600 seconds;
  4. sets the GitHub environment variables
     `PROGRAM_ASSISTANT_FEDERATION_RULE_ID` (per environment) and `ANTHROPIC_ORGANIZATION_ID`, deploys, then sets
     `PROGRAM_ASSISTANT_ENABLED=true`.

  The authentication history on the Console's Workload identity page shows
  why an exchange was refused; the API itself always answers an opaque
  `401 Authentication failed`.
- Each programme also needs `enabled: true` in its assistant settings and a
  connected WhatsApp number.

## Connecting the first number

What it takes, in order. `META_WHATSAPP_ENABLED` is already on; no organizer
has connected a number yet.

**Us, once**

1. In the Claude Console, make the federation rule for the production project
   accept both identities above, then set
   `PROGRAM_ASSISTANT_FEDERATION_RULE_ID` and `ANTHROPIC_ORGANIZATION_ID`.
   The AI reading test in Admin proves only the default identity, so check the
   reader identity with step 7.
2. In the Meta app, check that the webhook is subscribed to `messages` and that
   the app has live access to `whatsapp_business_messaging` and
   `whatsapp_business_management`.
3. Set `PROGRAM_ASSISTANT_ENABLED=true` and release. No wedding is answered
   until its own setting is on. Leave ticket reading off until its privacy line
   is published.

**The planner, about 15 minutes, then Meta's wait**

4. Have ready: a Meta business login that manages the WhatsApp Business account,
   and the phone, to read a code. A new number, or one already in the WhatsApp
   Business app; a number on ordinary WhatsApp has to leave it first. A
   two-step PIN on a new number must be turned off. A payment method on the
   WhatsApp account, or the test message fails with "payment needed".
5. In the Host app's message settings: **Connect WhatsApp**, and finish in
   Meta's window. The number shows as testing.
6. Wait for Meta to approve one message template, then send the test message to
   another phone. The number becomes active only when that message is
   **delivered**. Nothing can be answered before then.

**The wedding**

7. Open the wedding's Assistant settings. It shows the number and the name
   guests see. Choose languages, reply time and who gets passed messages, use
   **Try it**, then turn the assistant on. A planner with more than one number
   needs us to set which one the wedding uses: no screen does it yet
   (`whatsappSenderConnectionId`).
8. Check that each household has the phone number guests will write from. An
   unknown number is never answered, and goes to the planner.
9. From a phone on the guest list, send: a question the itinerary answers; "Can
   I talk to a person?"; and a photo. Expect an answer, a holding reply and a
   place in the planner's inbox, and the same again.
10. Set `program-assistant` to `on` in `tool/firebase/feature_states.json`.

**Tested without a number.** `assistant/firstNumber.test.ts` runs the live code
from WhatsApp's signed webhook to the reply: a question, a PDF ticket and its
yes, a request for a person, a stranger, a number still testing, a number that
is not this wedding's, and a forged webhook.

**Only a real number can prove** Meta's sign-in window and app access, template
approval, delivery, the file download, and that the federation rule accepts the
reader identity.

### The try-it AI fallback shares this federation

The try-it import AI fallback (#2062, `functions/src/platform/commands/aiFallback/`)
calls Anthropic with the same federation params and the same token source.
It has no params of its own. Its callables (the try-it import commands) set
no `serviceAccount`, so they run as the default Functions runtime identity,
`<project-number>-compute@developer.gserviceaccount.com`. This is the same
identity `previewProgramAssistantReply` uses. The federation rule's CEL
condition must list that identity's numeric id and email. The visitor
fallback has its own policy in code (on since 25 Dec 2026), whatever these
params say.

### Live test call

`adminAiFallbackTestCall` (Admin, then Settings, then Intake, then "AI reading
for try-it imports"; or `catch-admin`, below) proves the federated sign-in
before anything is switched on for visitors.
- It sends one fixed, fictional guest-mapping request: three headers and
  their shapes, no values. It goes through the same read path visitors will
  use.
- It ignores whether the visitor fallback is on, and it refuses without the
  two federation params.
- A paid test is charged against the fallback's US$50 monthly cap and writes
  an `aiFallbackAudit` row with `test: true`. Each admin gets 5 paid tests a
  day, and nothing is cached.
- `dryRun` stops after the token exchange and spends nothing.
- Admin or owner only.

The owner's steps, per project (dev first):

1. In the Claude Console, under Workload identity, open the federation rule
   for this Firebase project. Create it as in the steps above if there is
   none. Check that its CEL condition includes the default runtime identity:
   - `gcloud iam service-accounts describe <project-number>-compute@developer.gserviceaccount.com --format='value(uniqueId)'`
     gives the numeric id for `claims.sub`;
   - the email goes in `claims.email`.
   Keep the programme assistant's identities in the same condition.
2. In GitHub, under Settings, then Environments, set
   `PROGRAM_ASSISTANT_FEDERATION_RULE_ID` on that environment (`fdrl_…`)
   and `ANTHROPIC_ORGANIZATION_ID` (the organization UUID).
3. Deploy the backend, so the Functions read the new params.
4. Run the test in Admin: first "Check sign-in" (dryRun), then "Run test
   call". Or from a checkout, with an admin's Firebase ID token and an App
   Check token in `CATCH_ADMIN_ID_TOKEN` and `CATCH_ADMIN_APP_CHECK_TOKEN`:
   `node operations/src/admin-cli/main.mjs run organizer-intake.ai-fallback-test-call --project <firebase-project-id> --json '{"dryRun":true}' --apply --confirm organizer-intake.ai-fallback-test-call`,
   then the same with `{"dryRun":false}`.
5. Read the result:
   - `ok: true` with the tokens and cost means the path works.
   - Otherwise `failedStep` names where it stopped: `config` (a param is
     blank), `token_mint` (Google identity token), `token_exchange` (the
     rule refused; the Console's authentication history says why),
     `messages_call` (with its HTTP status), `schema` (the answer was the
     wrong shape) or `budget` (cap or daily test limit).

## Try it

`previewProgramAssistantReply({programId, requestId, text, householdId?})`
runs the same policy, fact pack, prompt, provider and budget, and sends
nothing. It needs the `communications` duty and allows 20 calls a minute.
It returns the answer, or the holding reply with the reason, or
`unavailable` when Catch has the assistant off.
