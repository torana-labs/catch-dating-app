NEW SHARED VERSION: `fb5a4741c1`, pushed as `codex/kit-next10` (same on `-next13`, `-next14`, `codex/kit-together`). New in it since `eb7f24aaa9`: the last rounds of pages, chats, planner, fields' folders and create, the words round up to `bd69068916`, forms 6, and my clean-up below. The analysis of everything runs right now; I write again only if it names one of your files.

WHAT IS DIFFERENT NOW
1. The standard words and the data notes of switches can't be passed any more. Gone: `copy:`, `fieldCopy:`, `validationCopy:` on fields, search, form rows, date/time pickers, confirm dialogs and the timeline; `contract:` and `contractExemption:` on switches, choice rows, tiles, chips, toggles and searches. The kit reads its words from the scope. Only what can hold a wrong value names a contract, through `limits:`.
2. If a merge clashes with that clean-up, take your own side of the file, then run this after `flutter pub get`; it takes them out again, as often as you like:
   git fetch -q origin claude/kit-sweep && mkdir -p /tmp/kit-sweep && git archive FETCH_HEAD sweep | tar -x -C /tmp/kit-sweep && bash /tmp/kit-sweep/sweep/run.sh "$PWD"
   Left for you are locals nobody reads any more (`copy`, `_exempt`); the analysis names them.
3. `CatchStack(gap: CatchStackGap.section, children: […])` as a plain column spaces its children like the page around it: 28, 40 in a wide pane, nothing for a section that draws nothing. It is the right way, not an old one.
4. New or renamed in the kit: `CatchPersonHeader(name, imageUrl or media, kicker, status, statusTone, line, about, note, actions)`, `CatchCountRow`, `CatchPersonRow(secondAction:)`, `CatchLinkRow(badge:)`, `CatchFactRow(icon:, support:)`, `CatchEventRow(action:)`, `AppTimeFormatters.timeSpan(start, end)`, `WholePhoneField`, `SavedWhenLeft`, `CatchSectionPartVariant` (was `…Role`).
5. No function in `lib` may return a widget, also not a `CatchEmptyState`. Write it in the page, or hand the body the `AsyncValue` and let `CatchAsyncBody` draw it.
6. GitHub's full run found things our own gates don't show. Please run these six before you hand over (one to two minutes together):
   dart run tool/audit/check_unused_dart.dart --check
   dart run tool/architecture/check_ui_composition_contracts.dart --check
   dart run tool/architecture/provider_graph.dart --check
   dart tool/audit/frontend_error_candidates.dart --check
   dart run tool/copy/check_mobile_copy_ownership.dart
   node tool/ui_capture/check_route_inventory.mjs --check
   And when you take out a gallery page, `git rm` its kept pictures under `test/goldens/baseline/widgetbook/corpus/` too.

Old ways left on all screens together: 308 (3,969 at the audit). The fourth set goes out as one pull request as soon as the last rounds are in, so hand over early, rather in two parts than late.
