# Keeping Score: UI/UX review (24 Dec 2026)

Tested on the iPad Pro 11" simulator, with shorter Monopoly and Simple Scoring passes on iPhone 17 Pro.
**[Seen]** = reproduced in the simulator. **[Code]** = read from the source, not reproduced.

## Verdict
The four modes look tidy on the happy path, and Monopoly is the most complete. The numbered items and flow
problems found in this review are now fixed. What remains is the consistency of the four modes (section 5).

## 1. Crashes and dead ends
1. **FIXED. Duplicate names crashed Simple Scoring.** Duplicate names are now rejected when added.
2. **FIXED. Duplicate names crashed a tournament match.** New duplicates are rejected, and in saved tournaments the second player is scored as "Name (2)".
3. **FIXED. Odd player counts stalled the tournament.** Round 1 now gives byes, and saved stuck brackets unstick on load.
4. **FIXED. An indefinite tournament match could not be finished.** It now has End Match.
## 2. Lost or wrong data
5. **FIXED. Editing a finished match did not update later rounds.** Later rounds are rebuilt, with a warning if results would be lost.
6. **FIXED. A saved Monopoly game could not be resumed.** Setup now offers Resume Game and warns before replacing it.
7. **FIXED. Submit Round accepted blank Skull King fields.** Bid and Tricks are now required, and unlikely trick totals or bids ask for confirmation.
8. **FIXED. Back left a Skull King game with no warning.** It now asks first.
9. **FIXED. End Game erased a Monopoly game without results.** Results now show first; Finish Game erases.

## 3. Flow and feedback
- **FIXED.** A Skull King tie now returns to the bracket for a replay.
- **FIXED.** A finished game offers View Results instead of Submit Round (Simple Scoring and Skull King).
- **FIXED.** Skull King tournament matches have a round stepper.
10. **FIXED.** Recording a result returns to the bracket.
11. **FIXED.** The bracket announces the champion.
12. **FIXED.** A tournament match has fixed players; only rounds are chosen.
13. **FIXED.** Starting short of the player count now asks for confirmation.
14. **FIXED.** The pencil renames a participant.
15. **FIXED.** History shows player count, date, time and winner.
16. **FIXED.** Return adds a player in Simple Scoring.
17. **FIXED.** Score fields accept negatives and have a Done button.
18. **FIXED.** The Monopoly description is optional, and the sheets say why the button is disabled.
19. **FIXED.** Monopoly setup shows only Back.
20. **FIXED.** Money and Transfer sheets scroll, with the button pinned at the bottom.

## 4. Readability and accessibility
21. **FIXED. Contrast was low** on Submit Round, Edit Scores and End Game. Buttons and accent text were darkened or given navy labels.
22. **FIXED. Score placeholders and disabled Start Game were nearly invisible.**
23. **FIXED. Skull King stepper -/+ was very faint.**
24. **FIXED. Dark mode washed out the Format control.** The app now ignores the system setting: light everywhere, dark on the navy Skull King screens.
25. **FIXED.** Info, trash, add/remove player, pencil and History icons have 44pt targets.
26. **FIXED.** Monopoly player cards are buttons.

## 5. Consistency
- Each mode has its own visual language, button style and setup form. Player entry works three or four different ways.
- **FIXED.** Skull King rejects duplicate names.

## What works
- The home screen is clear and scannable.
- Monopoly has undo, confirmations for sell and bankrupt, and quick amounts.
- Skull King's scoring screen is well grouped.
- A normal 2-player, 1-round match records the winner and scores correctly in the bracket.

## Fix first
1. ~~Block duplicate names (items 1, 2).~~ Done.
2. ~~Byes (item 3).~~ Done.
3. ~~End indefinite matches, return to the bracket, show a champion (4, 10, 11).~~ Done.
4. ~~Add "Resume game" to Monopoly (6).~~ Done.
5. ~~Darken the button and text colours (21, 22).~~ Done.

## Outside UI/UX
The Skull King zero-bid scoring bug noted here is fixed.

## Not tested
VoiceOver by ear, Dynamic Type, landscape, iPhone SE, Monopoly properties and transfers.
