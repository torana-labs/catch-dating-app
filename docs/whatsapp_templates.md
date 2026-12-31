---
doc_id: whatsapp_templates
owner: backend_platform
status: active
---

# WhatsApp Templates To Submit

The messages our own WhatsApp number can send first are templates Meta must
approve. This page holds the ones waiting to be submitted, word for word, and
what switching each one on takes. The wording lives in
`functions/src/domain/messaging/catchMessaging/catchTemplates.ts`; a test
(`catchTemplates.test.ts`) fails when this page and that file differ.

Submit each one in WhatsApp Manager, on our own number's account, exactly as
written. If Meta approves other words, change the file and this page together.

## Before You Submit

- Every variable is one line. The sender removes line breaks.
- `event_link` and `city_link` are full addresses on our own site.
- The four event messages are Utility: they are about a booking the person
  made. `city_open` is Marketing, because it is an invitation, even though the
  person asked for it.
- STOP already works: a reply of STOP to our number ends every WhatsApp message
  from us for that number, for good.

## Switching On

Emails need no template. Each switch is a Functions parameter of the
environment and is off everywhere until its owner approves it
(`tool/firebase/feature_states.json`).

| What starts | Switch | Also needed |
|---|---|---|
| Emails: booked, changed, cancelled | `EVENT_NOTICE_EMAIL_ENABLED` | Nothing. The email account is the one receipts use. |
| WhatsApp: booked, changed, cancelled | `EVENT_NOTICE_WHATSAPP_ENABLED` | Meta's approval of the first three templates; `whatsapp` out of the three `off` lists in `messageTypes.ts` |
| WhatsApp reminders | `EVENT_REMINDER_WHATSAPP_ENABLED` | Meta's approval of `event_starts_soon`; `whatsapp` out of `eventReminder`'s `off` list |
| "We're open in your city" | `CITY_OPENING_WHATSAPP_ENABLED` | Meta's approval of `city_open`; `whatsapp` out of `cityOpening`'s `off` list; then a person approves each city in Admin |

Every WhatsApp switch also needs `CATCH_WHATSAPP_REPLIES_ENABLED`, which is on
in production, and WhatsApp not stopped in Admin Settings, Messages.

An organizer is charged what WhatsApp charges for their event's messages, as
for receipts. We pay for `city_open`.

Until the owner decides otherwise, an event message goes by WhatsApp only to
someone who has said yes to our WhatsApp messages. Receipts don't wait for that
yes (`whatsappBeforeAnswer` in `messageTypes.ts`).

## The Templates

### `event_booking_confirmed`

- Category: Utility
- Language: English (`en`)
- Header, footer and buttons: none

```text
Hi {{1}}, you're booked. Your place at {{2}} is confirmed: {{3}} at {{4}}. See your event: {{5}}

Outmore sends this for {{6}}. Reply STOP to stop WhatsApp messages from Outmore.
```

| Variable | What it is | Sample |
|---|---|---|
| {{1}} | `first_name` | Asha |
| {{2}} | `event_name` | Lantern Supper |
| {{3}} | `event_time` | Sat, January 9, 7:00 PM GMT+5:30 |
| {{4}} | `event_place` | Harbour Hall |
| {{5}} | `event_link` | https://joinoutmore.com/events/abc123/ |
| {{6}} | `organizer_name` | Harbour Suppers |

### `event_details_changed`

- Category: Utility
- Language: English (`en`)
- Header, footer and buttons: none

```text
Hi {{1}}, the details of {{2}} have changed. It is now on {{3}} at {{4}}. See your event: {{5}}

Outmore sends this for {{6}}. Reply STOP to stop WhatsApp messages from Outmore.
```

| Variable | What it is | Sample |
|---|---|---|
| {{1}} | `first_name` | Asha |
| {{2}} | `event_name` | Lantern Supper |
| {{3}} | `event_time` | Sat, January 9, 7:00 PM GMT+5:30 |
| {{4}} | `event_place` | Harbour Hall |
| {{5}} | `event_link` | https://joinoutmore.com/events/abc123/ |
| {{6}} | `organizer_name` | Harbour Suppers |

### `event_cancelled`

- Category: Utility
- Language: English (`en`)
- Header, footer and buttons: none

```text
Hi {{1}}, {{2}} on {{3}} at {{4}} has been cancelled. Outmore sends this for {{5}}. For questions about the event, contact them directly. Reply STOP to stop WhatsApp messages from Outmore.
```

| Variable | What it is | Sample |
|---|---|---|
| {{1}} | `first_name` | Asha |
| {{2}} | `event_name` | Lantern Supper |
| {{3}} | `event_time` | Sat, January 9, 7:00 PM GMT+5:30 |
| {{4}} | `event_place` | Harbour Hall |
| {{5}} | `organizer_name` | Harbour Suppers |

### `event_starts_soon`

- Category: Utility
- Language: English (`en`)
- Header, footer and buttons: none

```text
Hi {{1}}, {{2}} starts soon: {{3}} at {{4}}. See your event: {{5}}

Outmore sends this for {{6}}. Reply STOP to stop WhatsApp messages from Outmore.
```

| Variable | What it is | Sample |
|---|---|---|
| {{1}} | `first_name` | Asha |
| {{2}} | `event_name` | Lantern Supper |
| {{3}} | `event_time` | Sat, January 9, 7:00 PM GMT+5:30 |
| {{4}} | `event_place` | Harbour Hall |
| {{5}} | `event_link` | https://joinoutmore.com/events/abc123/ |
| {{6}} | `organizer_name` | Harbour Suppers |

### `city_open`

- Category: Marketing
- Language: English (`en`)
- Header, footer and buttons: none

```text
Outmore is now open in {{1}}. You asked us to message you the day we opened. See what's on: {{2}}

This is the only message we'll send about it. Reply STOP to stop WhatsApp messages from Outmore.
```

| Variable | What it is | Sample |
|---|---|---|
| {{1}} | `city` | Pune |
| {{2}} | `city_link` | https://joinoutmore.com/?city=pune |
