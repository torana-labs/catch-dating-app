# catch-ui-rules

Use for any Flutter screen or kit change in the Outmore apps: building a
screen, changing a `catch_ui` piece, or reviewing how a screen looks.

Read: `docs/ui_rules.md` (the rules), `design/components/README.md` and the
piece's guideline under `design/components/guidelines/`, and
`docs/app_architecture.md` for the screen frame and layering.

Optional orientation:
`node tool/agent/context_pack.mjs --task ui-implementation --paths <the files you will touch>`.

Loop: find the `catch_ui` piece that owns what you need; build the screen
from pieces only; run `node tool/ci/check_flutter_workspace_analysis.mjs` (the gate CI runs; `docs/testing/catch_ui.md` explains the others); for a Host screen
run the Host audit before and after with `--baseline` and explain any
screen that got worse; go through "A finished screen" in the rules on every
screen you changed; attach before and after images when the look changes.

Failure modes to avoid: drawing a box, line or text style in a screen;
picking a font or a title size in a screen; adding a variant where an
existing piece fits; changing a value without changing the rule and the
audit rules file together; checking one width only.
