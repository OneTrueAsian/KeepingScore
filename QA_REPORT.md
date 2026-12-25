# Keeping Score: QA report (24 December 2026)

Tested the then-uncommitted working tree on `Dev-PC`.

**Update, same day: the High and Medium bugs have code fixes (M12 did not recur, but its cause was never
proven), and so do most of the Low ones.** Each bug row has a "Fix status"; the "Evidence" column is how the bug was originally found.
"Logic test" means the fixed code was run outside the UI (25 checks, plus 2,543,167 bracket-engine checks).

Two rounds, with testers running in parallel on iPhone 17 (iOS 26.1 and 27.3), iPhone SE (iOS 18.3) and
iPad Pro 11" (iOS 27.3), plus a code review with logic tests. The last committed build (`184c203`) was used
for the upgrade and downgrade tests.

**How far to trust each item**
- **App**: a tester reproduced it on a simulator (twice unless noted). I did not re-drive these myself.
- **Logic**: reproduced by running the code, not the UI.
- **Read**: found by reading the source only.

**"(ours)"** marks a bug that came from changes made in this session.

## High

| # | Area | Bug | Evidence | Fix status |
|---|---|---|---|---|
| H1 | Monopoly | **Selling a hotel prints money.** "– Hotel" refunds five levels but leaves 4 houses. On brown, buy for $50, sell for $125, repeat. `removeHouse` | App, Logic | Verified in app and by logic test |
| H2 | Monopoly | **The wrong player can win.** Net worth ignores houses and hotels, so building lowers it. `netWorth` | App (winner flip also with seeded data) | Verified by logic test |
| H3 | Monopoly | **Developed properties can be sold or transferred.** Selling loses the buildings' refund; transferring moves them to someone without the set. `sellPropertyToBank`, `transferProperty` | App, Logic | Verified in app and by logic test |
| H4 | Tournament | **The roster stays editable after the start.** Back from the bracket leads to a live Participants screen. Deleting a pending opponent can end in "TBD wins the tournament!"; tapping Start again turns a finished tournament Active with no champion; a late-added player never plays. | App, Logic | Verified in app and by logic test |
| H5 | Simple, Skull King | **A round submitted while Edit Scores is open is erased** when editing ends, and the round counter still advances. In Skull King, Cancel does it too. | App | Verified in app (Skull King Cancel; Simple blocks Submit while editing) |
| H6 | Tournament | **Going back to an older build wipes every saved tournament.** After creating a double elimination tournament, the old build shows no history, and just tapping Continue there overwrites the file. All tournaments were permanently lost; the Monopoly save survived. Any unreadable record should do the same. `TournamentStore.load` | App (downgrade), Logic | Verified by logic test, with limits (see below) |
| H7 | Simple | **Back discards a game in progress** with no confirmation, including tournament matches. | App | Verified in app. One miss on iOS 27.3: a score typed then Back at once left with no warning; a repeat with the score showing warned. Probably a lost keystroke, not proven |
| H8 | Monopoly | **The Transfer Property sheet does not scroll.** With 8 players, Confirm Transfer is off screen in landscape, and at the largest text size in portrait too. `PropertyTransferSheet` | App | Verified in app (8 players, property moved to Player 8) |
| H9 | Skull King | **(ours) Removing a player mid-round scores the hand wrong.** The card count is recalculated from the remaining players: with 8 in round 10, a zero bid scored 100 instead of 80. `cardsDealt` | App (once), Logic | Verified by logic test |
| H10 | Tournament | **Editing a result saves blank or non-numeric scores as 0** and lets the lower or tied scorer stay winner, with no warning. `saveEdits` | App | Verified in app (blank, lower score, tie) |

## Medium

| # | Area | Bug | Evidence | Fix status |
|---|---|---|---|---|
| M1 | Simple, Skull King | A tie crowns one winner with no mention of the tie. | App | Verified in app |
| M2 | Monopoly | Selling a hotel when the bank is out of houses puts more than 32 in play. | App, Logic | Verified by logic test |
| M3 | Monopoly | Selling a mortgaged property: the dialog says "Sell for $75", pays $0, and the property is gone. | App | Verified in app (dialog says "Sell for $0") |
| M4 | Monopoly | Bankrupt players can still claim property, add money and transfer money out. | App | Verified by logic test |
| M5 | All scoring | A 19-digit number crashes the app: Monopoly Add Money, Simple Scoring totals, Skull King bid. Unlikely input. | App | Verified by logic test |
| M6 | Monopoly | First token pick for player 2 changes player 1's token. | App | Verified in app |
| M7 | Tournament | The Add Players screen does not scroll. The list shrinks to nothing in landscape, with the keyboard up, or at the largest text size; at that size in landscape Start Tournament is off screen. | App | Verified in app |
| M8 | Tournament | **(ours)** The match screen's Skull King Rounds stepper, and its Classic/Rascal choice, carry into normal Skull King games. | App | Classic/Rascal choice verified in app; the rounds part by logic test only |
| M9 | Tournament | **(ours)** Back twice after a finished, unrecorded Skull King match discards it with no warning. | App | Verified in app |
| M10 | Simple | 0 rounds is accepted ("#1 of 0"). | App | Verified in app |
| M11 | Monopoly | A damaged save file is ignored silently and Start Game overwrites it. The save is also not atomic. | App; atomic write: Read | Verified by logic test |
| M12 | Monopoly | Buttons on the money Transfer sheet often do nothing until it is closed and reopened (5 of 8 openings on the SE). Cause unproven; check on a real phone. | App (simulator only) | Not reproduced on a simulator (several openings, one transfer completed); cause never proven, try a real phone. The suspected cause (a tap gesture over the whole sheet) was removed. '+ Add Money' also ignored a tap twice, just after opening or scrolling |
| M13 | Monopoly | The last solvent player can be bankrupted, leaving a Final Results screen with an empty winner. | App | Verified by logic test |
| M14 | Tournament | At the largest text size the bracket header crowds out the match cards; in landscape a match can barely be seen or opened, and the champion's name is cut off. | App | Verified in app (match cards reachable). Champion name cut-off not rechecked |
| M15 | Skull King | **(ours)** The Back arrow and keyboard "Done" are navy on near-black, from the accent colour change. | App | Verified in app |
| M16 | Monopoly | Undo is not saved, so after a relaunch a player who left cannot be brought back. | App | Verified by logic test |
| M17 | Monopoly | At the largest text size in landscape, the Add, Deduct and Transfer money sheets have no room: on Add and Deduct the typed amount is hidden while the money button stays active. | App (Transfer: layout only, keypad not opened) | Verified in app (Add Money typed amount visible; Transfer completed; Deduct not re-run) |

## Low

| Bug | Fix status |
|---|---|
| Unmortgaging rounds down | Fixed, logic test |
| Mark Bankrupt keeps jail cards | Fixed, not retested |
| History draft pushes the bracket twice | Fixed, seen in app |
| Transfer Property rows respond only near the text | Changed, not retested on iPad |
| Disabled Mortgage button looks enabled | Fixed, seen in app |
| Simple Scoring allows a 1-player game | Fixed: needs 2 players, seen in app |
| 20-digit round count disables Start silently | Fixed, seen in app |
| 22-digit bid gets the wrong message | Fixed, not retested |
| End Game drops unsubmitted scores silently | Fixed, seen in app |
| Edit-result keypad has no minus key | Fixed, keyboard with minus seen in app |
| "1 Properties", "$1500", "+ House" on a hotel | Fixed; property count, "$1,500" and "Fully built" seen in app |
| Back overlaps the tournament title; Monopoly banner short of the edges | Changed, not retested (the banner one needs a notched iPhone) |
| Keyboard toolbar covers the focused field on the SE | Fixed for the Simple Scoring name field; other fields not checked |
| Largest text size wrapping and clipping | **Partly fixed**: several buttons, match titles, and the token emoji on the money Transfer sheet. Retesting found "-50" wrapping on the quick amounts; fixed, seen in app. The same emoji fix on the property transfer rows and scoreboard is built, not seen. Other wrapping may remain |
| Monopoly tie says "Tie" but numbers players 1 and 2 | Fixed, logic test |
| Skull King: 8 players with optional cards could be dealt 9 | **Not changed**: you chose to keep the cap of 8 |
| White Back and alert buttons once after upgrading | **Not changed**: could not be reproduced on purpose |

New, found while retesting: if player names are typed with Return faster than a person types, a letter can
be lost. With a normal pause both names are accepted. In a later run, two whole short names (of five sent back to back) were dropped. Not fixed.

## Limits of the H6 fix (tournament data)

- The new build saves to `tournaments-v2.json` and imports the old `tournaments.json` once.
- Tournaments made in an older build **after** that import will not appear in the new one.
- "Delete All" leaves the old file in place.
- The go-back-to-an-old-build case was only simulated, by overwriting the old file. The upgrade case was
  run with the old build's real saving code and checked in the app.

## What passed in the original QA run

| Area | Passed |
|---|---|
| Skull King | Full Classic and Rascal games matched scores worked out from the rulebook; the 8-card cap; removing players between rounds; removing setup rows; Play Again; no carry-over of names or scores |
| Simple Scoring | Fixed and indefinite games, removal in both, negative scores, invalid input, 10 players, iPad both orientations |
| Tournament | Single, double and triple finished through the UI, also with Skull King results; 32-player double and triple to a champion with correct loss counts; ties stay replayable; relaunch mid-tournament; Delete All |
| Monopoly | Money, transfers, even building, 32-house and 12-hotel limits, Undo within a session, Leave Game ending a game, ties, resume |
| Upgrade | Tournaments and a Monopoly game made in the old build load and finish in the new one |
| iOS 18 and small screen | A full flow in every mode on an iPhone SE (apart from the items above) |
| Code review | Bracket engine: 2 to 32 players, three formats, 300 random runs each |

Some checks (12 hotels, the 32-player middle rounds and triple results, some Monopoly end states) used
prepared save files.

## Design choices (all decided)

| Item | What it does now | Checked |
|---|---|---|
| Submit Round and End Game below every player | Pinned to the bottom of Simple Scoring, side by side. With large text or in short landscape they scroll as before | Seen in app, with and without the keyboard; large text and landscape not checked |
| Two Monopoly players could pick one token | Taken tokens are faded and can't be picked. With 8 players all are taken, so tokens can't be changed | Seen in app with 2 players |
| Net worth didn't say what it counts | A note on the player sheet and Final Results | Seen in app |
| Byes used up match numbers | Only played matches are numbered, also in saved tournaments | Seen in app with 5 players |
| Empty drafts piled up | A new tournament replaces an empty draft | Seen in app |
| Match game choice reset | Each tournament remembers the last game used | Seen in app |
| 1-player Simple Scoring game | Start needs 2 players | Seen in app |
| Skull King with optional cards | Cap stays at 8 | No change |

Hide Start Tournament was already done as part of H4. Skull King's Submit Round is not pinned.

## Not tested

- **Real devices.** Worth checking on your phone:
  1. The money Transfer sheet buttons (M12), several openings in a row.
  2. Install over your current copy and check your saved tournaments and the Back and alert button colours.
  3. A tournament, a Skull King game and a Monopoly game at your usual text size, rotating once in each.
- The retests after the fixes ran on an iPhone SE (iOS 18.3), with a short Simple Scoring and Skull King
  setup pass on an iPhone 17 (iOS 27.3). The iPad was not re-run.
- Items marked "not retested" above have only been compiled and read.
