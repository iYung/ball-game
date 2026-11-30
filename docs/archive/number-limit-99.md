## Number Limit 99 Checklist

Design: `docs/archive/design/number-limit-99.md` (approved; open questions resolved with the recommended defaults: the extra solutions in puzzles 10 and 14 are accepted, there is no touch control, pasted matrix values stay unchecked).

### Rules for every task agent

- All paths are relative to the worktree `/tmp/claude-wt-49e485`. Read `CLAUDE.md` and `docs/testing.md` first.
- Edit only the file(s) your task names. Do not commit, do not use `git stash`, do not edit READMEs or `docs/` (other than marking your item `[x]` here, changing only your own line).
- Run one test file with `love . --headless <path>` (exit code 0 = pass). `love . --headless` with no path runs everything; do not use the full run as your task's check, because tests that are updated in a later wave are expected to fail until then.
- Start a wave only when the previous wave is finished. Tasks in one wave touch different files and may run in parallel.
- Temporary check scripts go in your scratchpad directory (a plain Lua unit script can be run with `love . --headless /absolute/path.lua`), never in `tests/`.

### Shared interfaces (exact)

1. **Limits.** `scalar_mul`, `edge_scale`: k in -99..99 (default 2). `scalar_add`, `edge_add`, `scalar_sub`, `edge_sub`: k in 0..99 (default 1). Editor INPUT 1, INPUT 2 and TARGET cells: -99..99. All clamp, no wrapping.
2. **`Ops.click(op, params, part, step)`.** `step` is an optional positive integer, default 1 when nil. `part == "left"` subtracts `step`, `"right"` adds `step`, the result is clamped to `Ops.range(op)`. `"centre"` ignores `step` (an edge turns once). `lua/game/ops.lua` makes no LOVE calls.
3. **Shift detection in scenes.** At the time of a left click: `local step = love.keyboard.isDown("lshift", "rshift") and 10 or 1` (one call with both key names).
4. **Stubs.** `Stubs.set_key_down(key, down)` sets or clears one virtual key. `Stubs.reset_keys()` clears all. The stubbed `love.keyboard.isDown(...)` returns true if any of its arguments is a virtual key that is down, else false.
5. **Runner step syntax.** The one-key-per-step rule is unchanged; the new fields live inside the step's argument table:
   - `{ click_cell = { x, y, part = "left"|"centre"|"right", shift = true } }` (`part` and `shift` optional; same for `right_click_cell`).
   - `{ click_button = { id = "editor:input_cell:1,1", part = "left", shift = true } }` (also with `label = "..."` instead of `id`; same for `right_click_button`). `part` is optional, default `"centre"`; `"left"` clicks at `x + w/6`, `"right"` at `x + 5w/6`, y at the centre.
   - `shift = true` holds virtual `"lshift"` for that one click only.

### Wave 1

- [x] Task A (no dependencies) — `lua/game/ops.lua`, `tests/test_ops.lua` — Raise the k ranges and give `Ops.click` the `step` argument (interfaces 1 and 2), so tiles can reach 99 quickly.
  - In `ops.lua`: `SCALE` becomes min -99, max 99; `SHIFT` becomes min 0, max 99. The `SHIFT` table is the add/sub range and has nothing to do with the Shift key: rename it (for example to `OFFSET_K`; note `Ops.OFFSETS` already exists and means something else, so `ADDEND` is a clearer choice) to avoid the confusion. Add `step` to `Ops.click` and update its comment. `Ops.validate` follows the ranges automatically.
  - In `tests/test_ops.lua` (its old expectations pin the old limit, which is being changed on purpose): update the min/max columns of `CASES`; the 25-click clamp loops no longer reach either limit, so reach them with a step (for example `Ops.click(op, p, "left", 10)` repeated 25 times) or with enough single clicks. Add cases: nil step moves by 1; step 10 moves by 10 both ways, including from missing `params.scalar`; step 10 clamps from near each limit (e.g. 95 -> 99, -95 -> -99, 5 -> 0 for add/sub) with no wrap; `"centre"` with step 10 keeps k and turns an edge once; ops without k ignore the step. Keep the existing assertions that are still true (e.g. `edge_sub` with scalar -1 is rejected).
  - Check: `love . --headless tests/test_ops.lua`.

### Wave 2

- [x] Task B (after wave 1) — `lua/headless/stubs.lua`, `lua/headless/ui_runner.lua`, `tests/test_ui_runner.lua` — Let UI specs Shift-click and click the sides of a named element (interfaces 4 and 5); today `isDown` always returns false and only `click_cell` has a `part`.
  - `stubs.lua`: keep a table of virtual keys; add `Stubs.set_key_down` and `Stubs.reset_keys`; replace the constant `love.keyboard.isDown` stub with the varargs version. Leave `love.mouse.isDown` unchanged. Unit tests that assign their own `love.keyboard.isDown` and restore it (`tests/test_game_scene.lua`) must keep working.
  - `ui_runner.lua`: share the part-to-x computation (rounded with `math.floor(v + 0.5)`, as `cell_click` does now) between `cell_click` and `button_click`. `cell_click` keeps its failure message `bad cell part '<p>'`; `button_click` fails with `bad part '<p>'`. `button_click`'s argument may be a string selector (no part, no shift) or a table. When `shift` is true, call `Stubs.set_key_down("lshift", true)` immediately before the click (before the mouse move and press) and `Stubs.set_key_down("lshift", false)` immediately after it, before the following frame. `UIRunner.run_spec` calls `Stubs.reset_keys()` before the spec starts and again after it ends, whether it passed or failed, so a key held when a scene errored cannot leak into later specs or tests.
  - `tests/test_ui_runner.lua` (fake scenes, add cases only): `isDown` is false by default and true for either argument position after `set_key_down`; a fake scene's `mouse_pressed` sees `love.keyboard.isDown("lshift", "rshift")` true for `shift = true` on both `click_cell` and `click_button`, and false on the next plain click; `part` left/centre/right on `click_button` gives the expected x; a bad part fails with the message above; shift is released after a spec whose `mouse_pressed` raises an error.
  - Check: `love . --headless tests/test_ui_runner.lua` and `love . --headless tests/test_game_scene.lua`.

### Wave 3

- [x] Task C (after A, B) — `lua/game/scenes/matrix_scene.lua` — Shift-click steps a placed one-cell op tile by 10. In `MatrixScene:_mouse_pressed_inner`, at the existing `Ops.click(tile.op, tile.params, Ops.part(mx - left, CELL_SIZE))` call, pass `step` from interface 3 as the fourth argument. Change nothing else: fixed and locked tiles, two-cell tile turning, **Mv** pickup, the eraser, placing, palette and right-click ignore Shift.
  - Check: `love . --headless tests/test_matrix_input.lua`, `tests/test_matrix_ops.lua`, `tests/ui/07_drag_drop.lua`, `tests/ui/20_two_cell_tiles.lua`, `tests/ui/26_mv_fixes.lua` (one command each). Do not run anything that loads the editor scene (Task D is editing it). New Shift coverage comes in wave 4.

- [x] Task D (after A, B) — `lua/game/scenes/editor_scene.lua` — Shift-click in the editor and the new cell range.
  - In `EditorScene:mouse_pressed`, at the `Ops.click(...)` call for a placed one-cell k tile, pass `step` (interface 3).
  - In `EditorScene:_cell_click(mat, r, c, mx, rect_x)`: the zones stay (left third subtracts, the rest of the cell adds), the amount becomes `step`, and the clamp becomes -99..99 (name the limit with a constant). A pasted value outside the range still shows as is and snaps into range on its first click (the existing clamp does this); do not add any range check to paste.
  - Spinners, palette, allowlist, two-cell turning, placing, eraser and right-click ignore Shift.
  - Check: with a temporary script in your scratchpad that builds an `EditorScene` as `tests/test_editor_two_sources.lua` does (`new_editor`, click via `ui_elements()`), replaces `love.keyboard.isDown`, and asserts step 1 / step 10 / clamping on a tile and on input and target cells. Do not click `editor:test` (it loads the matrix scene, which Task C is editing).

- [x] Task F (after wave 2) — `tests/test_two_source_prep_data.lua` — Widen both `for k = -9, 9` loops to `for k = -99, 99` so the test keeps proving there is no shortcut under the new limit. No other change; it must still pass (if it does not, report it; do not weaken the assertions or edit puzzle data).
  - Check: `love . --headless tests/test_two_source_prep_data.lua`.

### Wave 4 (after all of waves 1-3; test files only, no source changes)

If a check here fails because of a bug in the game or the runner, report it instead of changing the expectation to match.

- [x] Task E (after A, D) — `tests/test_editor_fixed_ops.lua` — `scalar=10` in `fixed_ops` is now valid, so the rejected case pins the old limit. Change it to `scalar=100` with message `Invalid scalar for scalar_mul: 100`. Add coverage that `fixed_ops` entries at the new limits (`scalar_mul` -99 and 99, an add/sub op 99) paste without `_paste_error` and survive Copy and Test, and that `scalar_mul` -100 and an add/sub -1 are rejected.
  - Check: `love . --headless tests/test_editor_fixed_ops.lua`.

- [x] Task G (after A, B, C) — `tests/ui/08_matrix_scene_ops.lua` — Update section 1 (`k_ops`), whose min, max and tile text pin 9. New values: scale ops min -99, max 99, texts `x99` / `x-99`; add ops `+99` / `+0`; sub ops `-99` / `-0`. Reach the limits with Shift-clicks (interface 5: `click_cell` with `shift = true`; add an optional argument to the file's `click` helper) so specs stay fast: 10 Shift-clicks reach max from the default, 20 reach min from max (check the count covers each op's whole range). Keep the plain-click step-of-1 and one-more-click-stays-at-the-limit assertions. Text assertions match substrings (`x9` also matches `x99`), so assert the full limit text. Do not change sections 2-5 unless one actually fails, and report why if so.
  - Check: `love . --headless tests/ui/08_matrix_scene_ops.lua`.

- [x] Task H (after A, B, D) — `tests/ui/14_editor_ops.lua` — Update the whole-matrix tile specs (`whole` table) to min/max -99/99 or 0/99 with texts `x99`/`x-99`, `+99`/`+0`, `-99`/`-0`, reaching limits with `shift = true` clicks and keeping the plain one-more-click-at-limit assertions (substring caveat: assert the full text). In `rejected`, `scalar=12` is now valid: change "scalar out of range" to `scalar=100` with message `Invalid scalar for scalar_add: 100`. Add one spec that pastes a definition with `locked` k tiles at the limits (e.g. `edge_scale` -99, `scalar_add` 99) and asserts they load and show their text, then Copy, erase, Paste keeps them.
  - Check: `love . --headless tests/ui/14_editor_ops.lua`.

- [x] Task I (after A, B, C, D) — new file `tests/ui/28_shift_click.lua` — UI specs (testing rule 1) for Shift-click, using only real input and interface 5. Useful references: `tests/ui/08_matrix_scene_ops.lua` (reaching puzzle 1 via `require("tests/support/shipped")`; never hardcode puzzle positions), `tests/ui/14_editor_ops.lua` (editor). Cover:
  - Game op tile (a scale tile and an add or sub tile): Shift right +10, Shift left -10, clamping at both limits without wrapping, a following plain click steps by 1 (no stuck Shift).
  - Editor op tile: the same.
  - Editor matrix cells, on `editor:input_cell:*`, input 2 (after clicking `editor:input_sel:2`) and `editor:target_cell:*`: plain click right/centre +1 and `part = "left"` -1; Shift +10 / -10; clamping at 99 and -99. Assert values the player sees: `{ assert_button = { label = "99" } }` matches a label exactly but fails as ambiguous if two elements share it, so use values that are unique on screen.
  - A pasted cell value outside the range (e.g. 500 and -500 via `set_clipboard` + `editor:paste`) is shown as is and snaps to 99 / -99 on its first click.
  - Shift has no effect elsewhere: Shift-click on the middle third of an edge tile turns it once and keeps k; turning a two-cell tile turns one step; Shift-placing places the default k; a rows spinner changes by one; the eraser still erases; in the game, an **Mv** click leaves k unchanged and a fixed or locked tile ignores Shift.
  - Check: `love . --headless tests/ui/28_shift_click.lua`.

- [x] Task J (after A, C, D) — new file `tests/test_shift_click.lua` — Unit test that either Shift key works, which UI specs cannot show (the runner only holds `lshift`). Replace `love.keyboard.isDown` with a varargs function that returns true only when `"rshift"` (then, separately, only `"lshift"`) is among its arguments, and restore the original even if an assertion fails (use `pcall` and re-raise). Click through public `mouse_pressed` / `mouse_released` at `ui_elements()` rects (not private methods) and assert a step of 10 on a game op tile (`MatrixScene`, see `tests/test_matrix_input.lua` for setup), an editor op tile and an editor matrix cell (`EditorScene`, see `tests/test_editor_two_sources.lua`), and a step of 1 when another key (not Shift) is down.
  - Check: `love . --headless tests/test_shift_click.lua`.

### Verification phase (not task items)

- Full suite: `love . --headless` runs every unit test and UI spec; exit code 0 required. Also run `love . --headless --coverage` for the 100 % `lua/game/` gate (slow, about 30 min on a single core; no concurrent runs).
- Docs: in `README.md`, the Range column of the op table, "results may be negative or larger than 9", the "Editing a placed tile" paragraph and the Puzzle editor section (cell range -99..99, Shift-click). In `docs/testing.md`, the step vocabulary (`shift` and `part` on `click_cell` / `click_button` and the right-click forms), the headless stubs description (virtual keys, `set_key_down`, `reset_keys`) and the mention of `28_shift_click.lua`.
- Rule 2: list every changed pre-existing test (`tests/test_ops.lua`, `tests/ui/08_matrix_scene_ops.lua`, `tests/ui/14_editor_ops.lua`, `tests/test_editor_fixed_ops.lua`, `tests/test_two_source_prep_data.lua`, `tests/test_ui_runner.lua`) with the reason, in the report and the PR: the old limit was changed on purpose; the other two are widened or extended coverage.
- Rule 4, by running the game: `-99`, `x-99` and `-99.0` fit game cells, editor grid tiles, editor matrix cells and HUD 4x4 cells; `x-99>!` fits a palette button.
- On the PR web preview: check Shift-click is detected. Touch devices have no Shift (accepted).
- PR description: mention the extra two-op solutions in puzzles 10 (Staircase) and 14 (Three-Step Elimination).
