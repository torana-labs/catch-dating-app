---
doc_id: shadow_organizer_profiles
owner: host_tooling
status: active
---

# Shadow Organizer Profiles

Owner decision, 20 Nov 2026. Some organizers already have a page on Catch that
nobody has claimed: Catch imported it, staff added it, or someone submitted it.
When the person who runs it signs into Catch Host with a phone number Catch
already holds for that page, Catch Host asks "Is this you?". It builds their
profile from the page and asks only for what is missing.

Each phone source has its own switch. Owner decision D2 (18 Dec 2026, the
prospect-to-organizer chain) turned on the two sources fed today,
`sales_crm_verified` and `staff_entered`; the other two have no feeder and
stay off.

## How it works

1. **The index.** `organizerPhoneLeads/{leadId}` maps one identity key to the
   organizers it was seen with. A key is a phone number or an email address,
   normalized by `functions/src/domain/organizers/phoneLeads/identityKeys.ts`.
   - The id is a keyed hash of the key. No document stores the number or the
     address itself.
   - Only phone leads are read here, at sign-up. Email leads are read by Sales
     identity matching (lead import), never offered to a signed-in caller.
   - Each entry names one organizer, the source that saw the number, how
     strong that source is, and when it last saw it.
   - The collection is server-only: client rules deny every read and write.
2. **Feeding it.** Triggers read the records that phones already arrive in. No
   front door changes. Each trigger returns at once while every source is off.
   | Source | Strength | Where it comes from | Wired |
   |---|---|---|---|
   | `self_verified_submitter` | strong | A number the submitter verified themselves while sending in their own page | Not now. Its only feeder, the website instant-draft tool, was retired in Nov 2026; a try-it import fills the visitor's own workspace, so there is nothing to claim. The source waits for a front door that collects a submitter's verified phone for a page they do not yet own. |
   | `sales_crm_verified` | strong | A phone or email endpoint staff marked verified on a sales contact relationship (`salesContactRelationships`) | Yes |
   | `staff_entered` | medium | A phone or email endpoint staff entered but did not verify, on the same records | Yes |
   | `public_page` | weak | A number printed on the organizer's public page | Not yet. No import keeps page phones today (listing approval clears `phoneNumber`), so the source has nothing to read until one does. |
3. **Finding a match.** Catch Host calls `findClaimableOrganizers` after sign-in.
   - The phone comes only from the caller's verified Firebase token, never from
     the request.
   - The answer lists up to five organizers that can still be claimed: not
     owned, not archived, not suppressed, not under another person's claim, and
     clear of the do-not-list.
   - Each candidate carries its public fields as the onboarding prefill, which
     fields are filled and which are missing, and source labels.
   - The answer never holds the phone or the lead id.
4. **Claiming.** The person claims through the existing `requestOrganizerClaim`.
   - When their verified phone matches an entry for that organizer, the claim
     request records `evidence: {kind: "phone_match", sources, strength}`.
   - Staff see that evidence in claim review. It is a hint, never approval on
     its own: a weak source is often a venue's or a shared line.
   - The request then waits for staff, exactly as today. If the person also
     passes the existing Instagram or Luma verification (#2096 registry), that
     verification approves the pending request at once.

5. **In Catch Host.** Organiser setup's step one reads the candidates
   (`hostClaimableOrganizersProvider`, `OrganizerClaimsRepository`).
   - Setup starts a new page (`HostSetupFindBody`), also while the read runs.
     What it brings stands under the form, so nothing moves: a read that failed
     says so there and can be tried again.
   - Pages it found are listed as "Is this you?": each page's name, city, logo
     and, in plain words, why it was found.
   - Tapping one opens the claim form (`HostSetupClaimFormBody`): the
     claimant's name and role, which `requestOrganizerClaim` requires.
   - Once sent (`HostSetupClaimSentBody`), setup shows what the page already
     has and what the host adds once it is theirs. The host does not retype
     what the page has; the missing fields are edited after approval, because
     nobody can edit a page before owning it. A page already waiting for this
     person's review goes straight to this view.
   - "Verify on the website now" opens `/claim/{organizerId}?requestId=…`,
     where the existing Instagram or Luma check hands the page over at once.
     The app builds no verification screen of its own.

## Privacy

- The phone or email is hashed with the server-held key, and no document
  stores it.
- The index is server-only and is never shown to clients.
- It is used only to suggest a claim to the verified owner of that number.
- Logs carry counts, never a phone, an email or a lead id.
- The hash key is the do-not-list key (`LISTING_SUPPRESSION_HMAC_KEY`) under
  its own namespaces: `phone-lead:` for phones (unchanged, so existing ids
  stay) and `identity-lead:` for every other key kind. No new secret is
  needed before a deploy, and no lead id can equal a do-not-list hash.
- A phone without its country code is completed only from a known market and
  only when its length leaves no doubt; the Sales trigger passes no market, so
  it indexes only numbers typed with their country code, as before.

## Switching it on

`functions/src/domain/organizers/phoneLeads/policy.ts` holds the switches. Since
18 Dec 2026 they read `enabled: true`, decision
`owner-2026-12-18-prospect-chain-d2`, with `sales_crm_verified` and
`staff_entered` on.
1. Set `enabled`, the owner's `decisionId`, and the chosen sources.
2. Catch Host already reads `findClaimableOrganizers` in setup step one
   (`apps/host/lib/onboarding/setup_find_screen.dart`); it needs an app release
   carrying that step before hosts see it.
3. Index records that already exist, because triggers only see new writes.
   This needs a one-off backfill over `salesContactRelationships`.
