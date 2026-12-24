# A debt that outlasts two Debt notices and Confiscation ends the Career in Bankruptcy, and its save is deleted

A pilot still in debt 5 minutes after the Confiscation notice is declared **Bankrupt** on their next arrival: the Career is over, the save is deleted at once (before the BANKRUPTCY notice shows), and nothing more is written for that Career. After the notice, a BANKRUPT end screen shows the debt and what the Career did; its one button opens the Title screen, where CONTINUE is dimmed and NEW CAREER starts a fresh main scene without asking. This is the game's first and only game over, and it reverses [ADR 0008](0008-career-replaces-the-run.md)'s "there is no game over". The rest of ADR 0008 holds: a crash is still settled in place by Recovery, without a reload.

**Status:** accepted. Decided in [#183](https://github.com/pkopczynski/lunar-lander/issues/183) (first raised in [#180](https://github.com/pkopczynski/lunar-lander/issues/180)), specified in [#196](https://github.com/pkopczynski/lunar-lander/issues/196), landed by [#217](https://github.com/pkopczynski/lunar-lander/issues/217). Partly supersedes ADR 0008.

## Why

With Goods bought on credit, Recovery fees and Repair all able to take the balance below €0, a debt without an end makes credit free money and going broke meaningless. The Debt clock warns twice (the first notice, then Confiscation, which sells the spare assets) and always leaves the ship in service, so the pilot has at least 15 real minutes and a way to fly the debt down before the end. Deleting the save at once, rather than when the end screen closes, means quitting can't undo it.

## Consequences

- The Economy decides Bankruptcy (the Debt clock's last stage, `Economy.DebtStage.BANKRUPTCY`, emitting `bankrupt`); the `CareerSave` only deletes the save and stops writing ([ADR 0011](0011-career-saved-as-one-versioned-json-file.md): it still decides no gameplay). Bankruptcy is the first gameplay path that deletes the save.
- The Career has an end: the Title screen must work with no save after a Career has been played in that scene (NEW CAREER then loads a fresh main scene).
- The end screen shows only stats the game already holds or derives (world time, ships owned, Contracts delivered from the Bank account); a richer Career summary is [#192](https://github.com/pkopczynski/lunar-lander/issues/192).
