# Event matches: screen drawings

Drawings of the screens for tournaments and judged stage turns, from the same
settings for both. Open the pages in a browser from a checkout; they use the
generated design tokens. All names are made up.

| Page | Who uses it |
|------|-------------|
| `1-host-live-board.html` | The host, on a phone and an iPad |
| `2-guest-page.html` | A guest, on the web and in the app |
| `3-judge-scoring.html` | A judge on stage turns, or a scorer on a court |
| `4-big-screen.html` | Everyone in the room |

Numbered notes mark data that was missing when they were drawn. Where a drawing
and the code differ, the code is right:

- `eventContests` now saves when a match was called, no-shows and progress, and
  a judge can change a mark until the host reveals the results.
- There is no court scorer role: anyone in the match enters its score.
- The final is planned last and on the first court, so its time and court on
  the big screen's "Up next" list are out of date.
- A match appears once on the host board, where action is needed. The drawing
  repeats some under "On now".
- Judges' marks and averages stay hidden from guests until the host reveals
  them.
- In Host, `CatchSection` draws the box around its rows.
