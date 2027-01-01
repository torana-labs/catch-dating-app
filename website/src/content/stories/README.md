# Host stories

`/stories/` and `/stories/<slug>/` are built and shelved: the page is written
(`content/playbook/pages/resources/stories.json`) but not served until real
stories exist. `docs/marketing_website_architecture.md` (Playbook pages,
Shelved pages) says how to switch it on.

A real story needs all of these before it goes in `hostStories.ts` or gets a
`story_detail/<slug>` page:

- **The organizer's written consent** to publish the story, their name and
  any figures and photos, with the date and where the consent is filed
  (`consent` in `hostStories.ts`). They approve the final text.
- **Real figures only**, each with its source: from their Catch records with
  the dates they cover, or self-reported by the organizer and marked as such.
  No estimates, averages or "up to" claims.
- **Photos with rights**: taken by or for Catch with the organizer's and the
  guests' agreement, or supplied by the organizer with permission to publish,
  saved under `website/public/assets/`.

Fictional stories for Storybook and tests live in
`website/src/stories/fixtures/hostStories.ts`. Never put a placeholder or
sample story in this folder or in shipped page content.

## The offer to first hosts (draft, for the owner to approve)

Not sent and not on any page. Send it only to hosts who already run events on
the site, one at a time, from the founder.

> Hi {name}, thank you for running {event} on {{brand.name}}. We're new, and
> we'd like to tell the story of a few of our first hosts.
>
> If you're up for it, I'll give you extra help with your next three events: I'll
> set them up with you, be on WhatsApp on the night, and go through the report
> with you afterwards. In return, we'd write your story together: a 30-minute
> chat, a few photos and the numbers you're happy to share.
>
> You read it first, and nothing goes up until you say yes in writing. You can
> change your mind later and we'll take it down. It's fine to say no, and it
> changes nothing about your account or your free days.

If they say yes, ask for this in writing and file it before publishing:

> I agree that {{brand.name}} may publish the attached story, with my name, my
> community's name, and the figures and photos in it. I've checked they're
> right, and the people in the photos agreed to be shown. I can ask for it to be
> taken down at any time.

- The help is for telling the story, not for praise: never ask for a good review.
- Say on the story page that the host got extra help from us.
- Three stories with written consent switch `/stories/` on.
