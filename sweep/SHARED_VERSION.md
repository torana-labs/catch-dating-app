NEWEST SHARED VERSION: `d51e90f417`, pushed as `codex/kit-next14` (same on `-next10`, `-next13`, `codex/kit-together`). Its analysis is clean. New in it since `eeaf389af8`: nearly everybody's second walk (live, create with the event's own pages, people, money, travel, forms, pages, chats, look, website and Admin), the lists by job, every screen off `CatchField`, buttons without sizes, the organizer pages, one rule for a span of time, and the checks that so far only GitHub's run showed.

WHAT IS DIFFERENT NOW
1. One command before you hand over: `node tool/ci/local_pr_gates.mjs --only fullrun` (2.5 minutes; with `semantic` and `generated` as before). Until the fields' and buttons' last parts are in, it still names `CatchField.*`, `CatchSliderInput` and `supportedChoiceValues` as unused. Anything else it names is yours.
2. Rows: `CatchLinkRow` and `CatchPersonRow` take `emphasis: CatchIndexRowEmphasis.unread` (was `unread: true`). Answers at the end of a row are `CatchRowEndAnswer(…)` (was `CatchRowEnd.answer`), also in `CatchPersonRow(action:)`. `CatchSettingRow(busy:, semanticLabel:)`, `CatchPersonRow(square:, preview:)`, `CatchLinkRow(iconTone:)`, `CatchFactRow(rank:, badge:, meter:, selected:)`. `CatchSettingsEntry` is a mixin: `with`, not `implements`.
3. Buttons: the place decides the size, so there is no `size:`. What floats over a photo or a map is 48 tall. A dock and the footer of a page sheet are never wider than 600.
4. Gone: `CatchSheet.standard` and the header with a glyph, a badge or a trailing piece, `CatchSkeleton.text` and `.card` (also on the web), `CatchAwaitedBody`, `listenToCatchMutationErrors`, `gapH2`, `CatchAvatar.count`, `CatchInsets.tileVertical`, `EventRunNumberField` (now `EventRunCountRow`), `OrderedPhotoGrid(contract:)`.
5. New: `CatchComposerInput(next: CatchComposerNext(…))` for what the next message answers, `CatchErrorBackButton(onPressed:)` on a page that is gone, `CatchLocalizedErrorBanner.mutation(title:)` for what failed, `HostConnectionCard` for every connected account, `CatchChoiceField(opensOn:)`.
6. A span of time: `AppTimeFormatters.timeSpan(start, end)`, on the website `timeSpan`. The end names its day, except a night that ends by 6:00 AM the next morning and lasts less than 12 hours. An event's times come from `event.localStartTime`, never from the phone's clock.
7. `tool/ui_capture/audit/old_ways.json` counts only wrong uses now: 52 places are left in all folders together (3,969 at the audit, counted a little wider then). `node tool/ui_capture/audit/old_ways.mjs --folder <yours>` names yours.
8. GitHub scores every picture of both apps and refuses a page that got worse (`tool/ui_capture/audit/audit_counts.json`). A sheet, a dialog and a loading shape are judged on their own now.
9. As before: no function in `lib` may return a widget; a body knows no provider; the apostrophe in `app_en.arb` is ’; the brand's name is read, never written out.

If a merge clashes with the clean-up of old options, take your own side and run
   git fetch -q origin claude/kit-sweep && mkdir -p /tmp/kit-sweep && git archive FETCH_HEAD sweep | tar -x -C /tmp/kit-sweep && bash /tmp/kit-sweep/sweep/run.sh "$PWD"

The fourth set goes out as one pull request as soon as GitHub's full run on this version passes. What comes later goes into the fifth: hand over in parts, as soon as a part is finished.
