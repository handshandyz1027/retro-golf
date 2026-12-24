# Shared retro pause menu

The course and putting scenes use the same `pause_menu.tscn` / `Scripts/pause_menu.gd` modal. It reuses `retro_menu_theme.tres`, PressStart2P, `retro_button.gd` and the existing click audio. No new artwork is required.

Production files modified:
- `golf_course.tscn`: replace the old texture-only overlay with the shared pause scene; keep the existing MENU control and connection.
- `Scripts/golf_course.gd`: delegate pause actions to the shared menu. Make the existing penalty timer pausable by setting its `process_always` argument to false.
- `putting_green.tscn`: instantiate the shared pause scene with its MENU control enabled.

Production files added:
- `pause_menu.tscn`
- `Scripts/pause_menu.gd`

Before-change copies of all three existing production files are in `Backups/pause-menu-20261111/`. No physics, scoring, statistics, settings, main-menu or restart/reset implementation was replaced.

The menu pauses SceneTree processing, leaving gameplay node process modes intact. The modal remains interactive using PROCESS_MODE_ALWAYS. Existing Settings opens above it and restores the paused state on BACK. A full-screen input blocker prevents clicks reaching gameplay; keyboard cancel opens/closes the pause modal or cancels the quit confirmation. Losing application focus opens the pause menu; returning focus does not automatically resume. There is one pause instance per gameplay scene, with duplicate-open guards.

MAIN MENU requires QUIT CURRENT ROUND? confirmation. CANCEL retains the current game. QUIT changes scenes without calling save_completed_hole, advance_to_next_hole, reset_hole or any statistics-finalization method. Main-menu music uses the existing main-menu startup logic. Completed-hole rewards remain saved by the existing StatsStore.

Executed validation:
- `tests/pause_runtime_smoke.tscn`: **44 checks, 0 failures**, using real course/putting scenes and an isolated in-memory statistics store. Checks menu wiring, retained ball/wind/aim/meter state, flight/bounce/roll freezing, penalty delay, putting meters/velocity, settings return, confirmation/cancel/quit, earned progress retention, duplicate-open prevention, 12 repeated cycles, focus-out/focus-in notifications, button depression, disabled styling and portrait bounds.
- Actual viewport mouse events: RESUME, putting MENU, SETTINGS, BACK, MAIN MENU, CANCEL and QUIT all passed.
- Existing Godot AI unit suites: **27 passed, 0 failed** (putting calibration, settings, stats). Dependency-cache caveat applies to editor unit tests; pause integration ran in a fresh game process.
- Runtime screenshots inspected for course and putting at **360 x 640**.
- Player statistics SHA-256 before and after testing: `882CF310A74A9654DEEC064A3AFFEBDA46CD3C64A4056F4D4362F88C0D545525` (unchanged).

Actual operating-system focus switching and mobile suspend/touch behavior still merit device testing; focus notifications were exercised programmatically. The integration fixture deliberately ends paused on putting. Stop it and run the normal game after testing.
