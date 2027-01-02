NEWEST SHARED VERSION: `8ba46718cb`, pushed as `codex/kit-next14` (same on `-next10`, `-next13`, `codex/kit-together`). It holds `main` with the fourth set and with the server changes of 2 January, and everybody's part of the fifth set that was handed over until 16:30 UTC.

NEW IN IT SINCE `c812e98ebe`
1. Two buttons side by side are one piece. `CatchActionRow(primary:, secondary:)` is a main action with a quiet one at the start edge, `CatchActionRow.equal([...])` is two equal ones; both take `CatchDockAction`s and stack by themselves when a label doesn't fit. `CatchPrimaryActionButton` is gone. The lint `catch_button_row_measures_labels` refuses two buttons in a `Row`, a `Wrap` or a stack in a row. A button fills its column up to 600 and is as wide as its words in a wider one.
2. A tap anywhere in a row's gray box opens the row. `CatchPersonRow.pick` takes `imageUrl:`, `support:` and `badge:`.
3. The top bar starts where the first pane's words start. The editor splits at a window of 1,016, a list and its detail at 600. `CatchFormScope.nothingRequired` says that no label there needs "Optional".
4. Gone with Look: `CatchEmptyState(surface:, variant:, padding:)`, `CatchErrorState(compact:)`, `CatchAvatar(status:, initials:, variant:)` and `.monogram`, `CatchMarker.live`, `CatchSkeleton.box(radius:)`, `CatchStack(minShare:, collapseBelow:, railWidth:, railSide:)`, `CatchStackSize`, the text style `numericMeta`. A notice inside a gray box draws no second box by itself.
5. Gone with Checks: `CatchBannerStatus(tone:)`, `CatchToolButton(status:)`, `CatchPolaroid(mediaOverlay:)`, `CatchSettingRow(semanticLabel:)`, `CatchStepper(unit:, enabled:)`, `CatchPaneHeader(action:)`, `CatchScreen.fullBleed(overlay:)`, `CatchDisclosureIcon(color:)`, `CatchLoadingIndicator(size:)`, and the theme for plain Flutter buttons, bars, cards, chips and menus. `CatchStack.rail` has no gap to set. `CatchTicket` has one `code:`, which only the scanner reads.
6. Numbers in one line stand level (`CatchMetricSection` does it).
7. A form that was deleted: `hostFormIsGone`, `hostFormUnread`, `HostFormGoneBody` (`apps/host/lib/forms/form_gone_body.dart`).
8. The web has typed fields: `CatchNumberField`, `CatchMoneyField` (the smallest coin all the way), `CatchDateField`, `CatchTimeField`, `CatchMomentField` (an ISO time in UTC, shown on the reader's clock). `onChanged: null` locks one.
9. New lints: `catch_label_belongs_to_its_field`, `catch_only_the_saving_button_waits`. New limits: taps that are dropped 8, failures that leave 6, spinner pages 8. `local_pr_gates.mjs --only fullrun` runs two more checks.
10. Guest app: a page under You (Your forms, Edit profile, Activity) lies over the tabs. A page that is pushed from several places needs `parentNavigatorKey: keys.root` in the router.

STILL TRUE
- The old field is gone: use the typed fields. Tests find a typed box as `CatchFieldInput` by its `label`.
- One chip: `CatchChip.selectable(label:, selected:, onChanged:, count:, dot:)`. `CatchChoiceInput` only picks several.
- While a dock or a sheet saves, the page under it takes no tap and no typing, and a swipe, a tap outside and Back wait. A page needs no `if (saving) return`. A test taps a field again before it types after such a wait.
- Offline: `CatchErrorState` and `CatchLocalizedErrorBanner` say "Check your internet and try again" by themselves. A failure whose cause you know passes its own `icon:` and keeps its words.
- An event's times: `event.localStartTime`, `localEndTime`, `localTime(instant)`. A length of time in words: `durationText(l10n, minutes)`.
- One running write never stands in for another: key the mutation by its target, show the work on the row that was pressed, and where only the last choice counts use `WritesInTurn` or `SavedWhenLeft`. Each such place has a test that changes two things quickly.
- Loading: `CatchAsyncBoundary` wants `sample:` or `loadingBuilder:`. A part of a page or sheet that is still being read is the section's own last row: `CatchSection(more: CatchSectionMore(label: …, status: CatchButtonStatus.loading, onPressed: () {}), children: const [])`.
- Rows by their job: `CatchLinkRow`, `CatchPersonRow`, `CatchEventRow`, `CatchReviewRow`, `CatchSettingRow`, `CatchCountRow`, `CatchChoiceRow`, `CatchTaskRow`, `CatchFactRow`. A plan with times is `CatchTimelineList`.
- Words: an event's chat is its "Event chat", "Groups" is only the list's name; a practice event is a "practice run". The apostrophe in `app_en.arb` is ’. The brand's name is read, never written out.
- No function in `lib` returns a widget, a body knows no provider, no gap is set by hand. A new kit widget, internal ones too, needs a gallery page under its exact name with its states as a literal `const [...]`, and a member record. A kit option that nobody sets fails.
- Before you hand over: `node tool/ci/local_pr_gates.mjs --only semantic`, `generated` and `fullrun`, the analysis, the tests of the packages you changed and the root source tests. What they name is yours.

If a merge clashes with the clean-up of old options, take your own side and run
   git fetch -q origin claude/kit-sweep && mkdir -p /tmp/kit-sweep && git archive FETCH_HEAD sweep | tar -x -C /tmp/kit-sweep && bash /tmp/kit-sweep/sweep/run.sh "$PWD"

WHEN. The fifth set closes tonight: hand over what is finished by 21:00 UTC on 2 January, in parts, each part merged with this version. It goes through the full run on GitHub during the night and onto the main version on 3 January. What comes later goes with the last clean-up on 4 January.
