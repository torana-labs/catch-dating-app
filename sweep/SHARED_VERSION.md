NEWEST SHARED VERSION: `c812e98ebe`, pushed as `codex/kit-next14` (same on `-next10`, `-next13`, `codex/kit-together`). It holds `main` with both server changes and the four new cities. New in it since `d51e90f417`: the old form field is gone, one chip is left, and nearly everybody's next part.

WHAT IS DIFFERENT NOW
1. The old field is gone: `CatchField`, `CatchFormList`, its descriptors, `CatchSliderInput`. Use the typed fields (`CatchTextField`, `CatchNumberField`, `CatchMoneyField`, `CatchStepperField`, `CatchChoiceField`, `CatchMultiChoiceField`, `CatchDateField`, `CatchTimeField`, `CatchDurationField`, `TimeZoneField`, `CatchPhoneField`, `CatchPickerField`). Tests find a typed box as `CatchFieldInput` by its `label`.
2. One chip: `CatchChip.selectable(label:, selected:, onChanged:, count:, dot:)`, off with `onChanged: null`. `CatchChip.choice(… onPressed: x)` becomes `CatchChip.selectable(… onChanged: (_) => x())`. `CatchChip.removable(onRemove: null)` is a chip that can't be taken away now. `CatchChoiceInput` only picks several.
3. Also gone: `CatchDialog.confirmation`, `CatchRowEnd.action` and `.valueBadge`, `CatchMarker.number`, `CatchRowEndValue(detailTone:)`, eleven options of `CatchButton.text`, `CatchButton(alignment:)`, `CatchDurationField(optional:)`, `CatchPolaroid(accentColor:)`, `CatchIndexRowBadge(dot:)`.
4. A sheet that saves waits for a swipe, a tap outside and Back by itself (`CatchSheet.sections` and the share card). While a dock saves, the page takes no taps. So a page needs no `if (saving) return` under either. `showCatchBottomSheet` takes only `context` and `builder`.
5. Offline: `CatchErrorState` and `CatchLocalizedErrorBanner` say "Check your internet and try again" by themselves while the phone has no connection. A failure whose cause you know passes its own `icon:` and keeps its words.
6. An event's times: `event.localStartTime`, `localEndTime`, `localTime(instant)`. The lint `catch_event_time_on_its_own_clock` refuses the phone's clock. A length of time in words: `durationText(l10n, minutes)`.
7. One running write never stands in for another. A control that looks pressable but drops the tap while something else runs is counted now (`droppedTap` in `old_ways.json`, 15 left). Show the work on the row that was pressed, and key the mutation by its target.
8. Loading: `CatchAsyncBoundary` wants `sample:` or `loadingBuilder:`. A form that doesn't load, or is gone, goes through `hostFormUnread`. A wide page's narrow order is `stacked:`.
9. The kit counts its own weak spots: `dart run tool/design/check_kit_rules.dart`, limits in `tool/design/kit_rules.json`. A new kit option that no page sets fails.
10. Every new kit widget, internal ones too, needs a gallery page under its exact name, with the states as a literal `const [...]`, and a member record.
11. One command before you hand over: `node tool/ci/local_pr_gates.mjs --only fullrun`, beside `semantic` and `generated`. Everything it names is yours now.
12. As before: no function in `lib` may return a widget; a body knows no provider; the apostrophe in `app_en.arb` is ’; the brand's name is read, never written out; no gap set by hand.
13. One set of rows. `CatchIndexRow` is the kit's own now, and so are `CatchRowEnd` and the densities. A page builds the row by its job: `CatchLinkRow`, `CatchPersonRow`, `CatchEventRow`, `CatchReviewRow`, `CatchSettingRow`, `CatchCountRow`, `CatchChoiceRow`, `CatchTaskRow`, `CatchFactRow`. A plan with times is `CatchTimelineList`. Gone: `CatchSection(timeline:)`, `metaTone`, a value's second line, the marker's check, `HostGroupThreadRow`. Tests look for the row by its job and its `title` or `name`.
14. Words: an event's chat is its "Event chat", "Groups" is only the list's name; a practice event is a "practice run".
15. A guest's booking commands are keyed by event: `EventBookingController.bookMutation(event.id)`, and `cancel`, `joinWaitlist`, `leaveWaitlist`, `acceptWaitlistOffer`, `declineWaitlistOffer` alike.
16. Back on a page with nothing beneath it (opened by a link, a push or a jump) goes Home in the guest app: `CatchWorkspaceBackScope` above its Navigator answers last. A page needs nothing for it; it calls `CatchWorkspaceBackScope.goBack(context)` or `.finish(context)` as before.
17. A part of a sheet that is still being read is the section's own last row: `CatchSection(more: CatchSectionMore(label: …, status: CatchButtonStatus.loading, onPressed: () {}), children: const [])`. `EventAssistanceLoadingSection` is gone.

`POINTS_LEFT.md` beside this file lists what is left of the 174 points, by session.

If a merge clashes with the clean-up of old options, take your own side and run
   git fetch -q origin claude/kit-sweep && mkdir -p /tmp/kit-sweep && git archive FETCH_HEAD sweep | tar -x -C /tmp/kit-sweep && bash /tmp/kit-sweep/sweep/run.sh "$PWD"

The fourth set goes out as one pull request from this version. What comes later goes into the fifth: hand over in parts, as soon as a part is finished.
