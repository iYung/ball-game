## Goal

In the puzzle editor, **Test** must not start a puzzle unless the board has a sink and at least one source. Today Test silently invents the missing ones (source at (1,1), sink at (10,10)), so the player can start a board they did not build.

| On the board | Test |
|---|---|
| Sink and **SRC** | starts |
| Sink and **SRC2** only | starts (Source 1 is still added automatically, as today) |
| Sink and both sources | starts |
| Source but no sink | blocked |
| Sink but no source | blocked |
| Neither | blocked |

## Affected files

- `lua/game/scenes/editor_scene.lua`: the rule, the Test button's state, the message
- `tests/ui/`: a new spec; existing specs that Test an incomplete board
- `tests/*.lua`: existing editor unit tests that Test an incomplete board
- `README.md`: "Puzzle editor" section
- `docs/testing.md`: note on the editor command buttons and the new spec

## What changes

- While the rule is not met, `editor:test` is registered with `enabled = false` and drawn dimmed.
- Clicking the dimmed button stays in the editor and shows a short red message naming what is missing, in the same place and for the same duration as the Paste errors:
  - `Place a source first`
  - `Place a sink first`
  - `Place a source and a sink first`
- The state follows the board. Placing the missing tile enables Test. Erasing it, removing a source by resizing its input so it no longer fits, or pasting a definition that ends up without one disables Test again.
- "On the board" means a tile is actually placed. A pasted definition whose source or sink was skipped because it overlapped another tile counts as missing it.

## What stays the same

- **Copy** is never blocked. It still writes the default source and sink for an incomplete draft, so pasting that draft places them and Test is then enabled.
- A board with only SRC2 still gets the default Source 1 on Test and Copy.
- **Paste** accepts the same definitions as before.
- No pusher is required to open Test.
- The puzzle scene, shipped puzzles and normal play are untouched.

## Existing tests

Some existing tests press Test on a board with no source or no sink (for example the "test button opens matrix scene" spec in `tests/ui/12_editor.lua`). That expectation becomes wrong because of this change. They get the missing tiles added to their setup, with their assertions unchanged, and each one is listed in the verification report and PR.

## Open questions

None. Decided with the user:

- Either source satisfies the source requirement.
- Only Test is blocked, not Copy.
- A blocked click explains why.
