FRESH EYES: LOOK AT PAGES THAT SOMEBODY ELSE BUILT
Everybody has walked their own folders twice. Whoever built a page no longer sees what is odd about it, so now each session takes another one's folders. Your message says which.

1. Branch from the shared version: `claude/fresh-<the folder you look at>`.
2. Draw every picture of those pages: `node tool/ui_capture/audit/run.mjs --app <host|consumer> --ids <ids> --phones 390x812 --pixel-ratio 2 --out <folder outside the repository> --run-id fresh`, then the same with `--text-scale 2`, and the wide ones (1,024). The ids of a page stand in `tool/ui_capture/capture_coverage/<route>.json`.
3. First look at all of them side by side, as somebody who sees the app for the first time. Only then read code.
   - Do these pages look as if one person had made them? What sticks out?
   - Is the page's one job clear at first sight, and is its main action where the thumb is?
   - Does something stand there only because a piece was at hand, and not because this page needs it? That is the fault the owner minds most: a piece that is right in one place, taken over without thinking in another.
   - Do a photo, a name and the sentence that explains them read as one unit?
   - Is anything said twice, or said by a sentence where the page already shows it?
   - Two pages that do the same job: do they do it in the same way, also across the Host and the guest app?
   - What is missing: a page while it loads, empty, failed, with one thing, with forty things, with long names, with a long price?
   - Is every sentence true? Follow the ones about money, messages, places and times to what the code does.
   - Press two things quickly one after the other. Are both done?
4. Mend what you find, straight in that folder, together with its tests. If a mend changes what a page is for, or needs the owner's taste, draw it, don't build it, and send me the picture with one sentence.
5. The folder's own session may still hand over work there. Before you change a file look at `git log --since="6 hours ago" --all -- <file>`; if somebody is on it, tell them in the report to me and take the next page.
6. Fewer lines is part of it: the same job built twice becomes one piece, and what nobody needs goes.
7. Report in this form: pictures looked at; what you changed for the people who use it, in plain words, the most important first; what you found and left, with the reason; lines added and removed by kind (screens, tests, rest); before and after pictures of the five pages that changed most.
