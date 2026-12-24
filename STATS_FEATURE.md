# Stats & Trophy Room

Implemented directly in the existing 360 x 640 Godot project. Main-menu artwork, physics, meters, putting projection, music settings and existing scorecard popup are preserved.

## Files

Created:
- stats.tscn — interactive Stats screen.
- Scripts/stats_screen.gd — handicap, recent-round selection, historical scorecards, lifetime totals, scrollable trophies and BACK navigation.
- Scripts/stats_store.gd — independent statistics storage, round/hole identities, penalty event tokens, 25 achievements and handicap calculation.
- Scripts/trophy_icon.gd — native pixel icons, with locked/unlocked palettes.
- tests/test_stats.gd — 12 isolated automated tests.
- tests/stats_runtime_smoke.gd and tests/stats_runtime_smoke.tscn — integration fixture; never writes the actual player statistics.
- tests/stats_restart_probe.gd and tests/stats_restart_probe.tscn — verify the integration snapshot in a fresh game process, then delete test data.
- STATS_FEATURE.md — this implementation and validation record.
Godot also creates .uid sidecars for new scripts.

Modified:
- Scripts/game_manager.gd — loads statistics; calls isolated statistics hooks from actual shots, putts, penalties and completed holes; starts an identified round when NEW ROUND is played.
- Scripts/golf_course.gd — forwards actual penalty requests through GameManager.record_penalty, preserving the original stroke and reset behavior.
- Scripts/main_menu.gd — connects the existing STATS button to stats.tscn.

Backup before edits:
Backups/before-stats-20261111-201230.zip contains the original scripts, tests, gameplay/menu scenes, project configuration and shared UI resources. No existing artwork was overwritten.

## Scoring and persistence

Real counted rounds begin via NEW ROUND / course selection. Running a gameplay scene directly without starting a round remains practice: no lifetime scores or achievements are awarded.

Existing course ball_holed and putting putt_holed handlers still call GameManager.save_completed_hole. That function forwards the existing hole/par/strokes/putts data without replacing the gameplay scoring system.

Lifetime scoring and trophy progress save at each completed hole. Penalties save immediately when requested; each shot has one stable token, preventing repeated signals from creating extra penalties. A round ID plus hole number prevents re-awarding an already recorded hole, including after a hole restart. An explicit new round gets a new ID and may legitimately earn further progress. Abandoned rounds retain earned lifetime progress but never enter history.

Storage: user://fore_stats.json. Commits write a temporary snapshot, retain the previous complete version as .bak, then rename the new snapshot into place. On invalid JSON, load the previous backup. If both copies are unreadable, or the format is newer, leave existing files untouched and display an error on Stats. Settings remain in the existing separate fore_settings.cfg.

There was no previous persistent stats/handicap save to migrate. Existing settings are not modified. Earlier unsaved sessions cannot be reconstructed. This feature does not add a resume-round system.

Recent history retains the latest ten complete 9- or 18-hole scorecards; the screen offers the newest five, selectable to see all individual holes. Lifetime totals and separate all-time 9-/18-hole bests are not limited to ten rounds.

Handicap uses score relative to par, normalized as relative_score * 18 / holes. Rounds one through three use their average and display ESTIMATED. From round four onward, use the lowest three normalized results from the last ten completed rounds. Save the value and change from the previous calculation after every full round.

## Visuals

Live Godot Control nodes display all values; no statistics are baked into images. Shared PressStart2P font, matte green-and-white buttons, dark forest panels and small gold accents match the existing menus. Pixel trophy icons are drawn locally, requiring no new PNGs. Native scroll containers support trophy/history scrolling; LIFETIME opens detailed counters, and historical scorecards have BACK navigation.

## Validation actually run

- All 22 automated tests passed: 6 putting calibration, 4 settings, and 12 new statistics tests.
- Statistics tests covered real score categories, duplicate holes/rounds, penalty deduplication, quitting mid-round, persisted trophies, mixed-length handicap normalization, estimation boundary, latest-ten history, lifetime bests, streak resets, backup recovery and preservation of newer save formats.
- Runtime integration fixture: 26 checks, 0 failures. Opened Stats through the actual main-menu button; navigated BACK; launched a round through existing course selection; hit the course ball; invoked a real penalty request; completed a course hole through ball_holed; advanced holes; transitioned to putting; completed via putt_holed; finalized 9/18-hole rounds; opened a recent card through its real pressed signal; navigated scorecard/lifetime/BACK; scrolled trophies; checked live updates and populated 360 x 640 bounds.
- Fresh game process: FORE_STATS_FRESH_PROCESS_RELOAD: PASS. Reloaded the isolated fixture, checked totals/cards/handicap and rejected a replayed hole.
- Visually inspected both empty and populated screens at 360 x 640. Populated fixtures were explicitly labeled TEST DATA. The final player screen remains empty until actual play.
- All fresh game launches reported no current-run errors. Existing editor log case-mismatch warnings refer to old lowercase script paths; no lowercase res://scripts references were found in current project scripts/scenes during this change.
- The automated runner warns about editor preload caching; production integration and restart checks used freshly launched game processes.

To rerun: use Godot AI test_run for automated suites. For integration, run tests/stats_runtime_smoke.tscn, allow it to print FORE_STATS_INTEGRATION, then stop and launch tests/stats_restart_probe.tscn. These use only user://test_fore_stats_* files.


## Stats polish and saved-data audit

Inspected the existing player save before changing code. Its only completed round contains nine par-5 holes (45 total par), 37 strokes, -8 relative to par and normalized -16.0. The cached handicap was already -16.0, and the runtime Label was verified as -16.0. No positive-sign formula bug was found. The updated display emphasizes the sign and UNDER PAR status. Handicap now derives its signed differential from complete individual hole scores, ignores incomplete cards and recomputes stale caches on load in memory. Load does not rewrite the existing history or award progress.

The player had exactly five saved unlocks: First Scorecard, Hot Streak, Red Numbers, Bogey-Free, and Breaking 40. The count now explicitly checks known unlocked IDs, not partial progress, while preserving saved award records.

Recent Rounds now shows the newest three with a height based on the actual number of entries. ALL ROUNDS opens the entire retained history (up to the existing last-ten storage limit). Scorecard BACK returns to its originating preview or history view. The trophy list gains the freed space. Icons now use integer-scaled 16x16 pixel sprites for golf flags, birds/eagles, trophies, putters, scorecards, water, and score penalties. Descriptions use larger wrapping text and their containment was tested for all 25 entries. Lifetime retains its existing screen and now includes separate best 9-/18-hole values.

Modified in this pass:
- Scripts/stats_store.gd
- Scripts/stats_screen.gd
- Scripts/trophy_icon.gd
- tests/test_stats.gd
- tests/stats_runtime_smoke.gd
- STATS_FEATURE.md

Backup: Backups/stats-polish-20261111-203129/ contains the original relevant code and both player save snapshots. Both live fore_stats.json and fore_stats.json.bak were hash-compared afterward and remained byte-for-byte unchanged. No gameplay, settings, audio, main-menu artwork, or achievement definitions were changed.

Validation executed after the updates:
- 26 automated tests passed, including explicit under/even/over par cases for 9 and 18 holes, incomplete-card rejection, stale-cache repair without save/history changes, and unlocked-vs-partial trophy counting.
- 83 fresh-game integration checks passed, including navigation to recent/history scorecards and back, Lifetime best-score fields, all 25 progress values/targets, description containment and populated 360x640 bounds.
- A second, freshly launched game process successfully reloaded the isolated integration save and rejected a duplicate event.
- Fresh launches reported no current-run errors; no new editor log errors were observed.
- Visual checks used the real player data and explicitly labeled isolated test fixtures. Physical iPhone touch behavior and an exported device build have not been tested.
