# Editor Move Mode

## Goal

Let the puzzle designer move a placed piece without erasing it and placing it again. Today that is the only general way to move something, and it loses the piece's settings (*k*, edge, facing, pusher letter). A new **Mv** button in the editor palette selects a move mode in which pieces are dragged and dropped, behaving like the game's **Mv** tool.

## Affected files

| File | Change |
|---|---|
| `lua/game/scenes/editor_scene.lua` | **Mv** palette button, drag state, drop rules, preview |
| `tests/ui/28_editor_move.lua` | New UI spec, driven by real input |
| `README.md` | Describe Move mode in the "Puzzle editor" section |
| `docs/testing.md` | Add `editor:pal:move` to the editor element ids and mention the new spec |

## What changes

### The Mv button

- A palette button labelled `Mv`, id `editor:pal:move`, immediately before **Erase**, which shifts right to make room. This is the same order as in the game, and the bottom bar has space for it without moving the command buttons.
- It is selected and highlighted like any other tool, appears in `ui_elements()`, and is clicked through the same hit-testing.

### What can be moved

Any single placed piece: **SRC**, **SRC2**, **SNK**, **GAP**, a pusher, or any op, including the two-cell matrix ops. The default source and sink positions used by Copy and Test are not pieces on the board, so there is nothing to drag until they are placed.

### Dragging

- With Mv selected, a left press on any cell of a piece picks it up. A press on an empty cell does nothing.
- The grabbed cell stays under the cursor. Grabbing a source by its lower-right cell, or a matrix op by its right operand, keeps that cell under the pointer while dragging.
- The piece stays in the grid until release and is drawn as lifted. The draft never lacks a piece mid-drag, so nothing derived from the board (such as the **SRC 1** / **SRC 2** labels) changes while dragging.
- A preview covers the piece's whole footprint: green where the drop is valid, red where it is not. A footprint partly off the board is red on the cells that are on it. With the cursor off the grid there is no preview.

### Dropping

- A drop is valid when every cell of the footprint is on the board and free. The held piece's own current cells count as free, so a large source or a matrix op can be shifted by one cell.
- A valid release moves the piece. Any other release, including off the grid, leaves it where it was. Nothing is overwritten, swapped or deleted.
- A move keeps all of the piece's state: op, *k*, edge, facing, pusher letter, source number and size. Copy and Test use the new position, including for the sources and the sink.

### Plain click

A press and release without moving the piece changes nothing. In Move mode a left click never edits *k* or an edge and never turns a matrix op.

### Right click

- While a piece is held, a right click cancels the drag and erases nothing. The later left release does nothing.
- Otherwise a right click erases, as it does now, with Mv selected too.

### Keys

- `T` while a matrix op is held turns the held piece clockwise. It turns freely, the preview shows whether the new orientation fits, and the grabbed operand stays under the cursor. The new facing takes effect only on a valid drop; a cancelled or invalid drop keeps the original facing.
- `T` while any other piece is held does nothing. It does not turn another tile or the selected tool.
- `T` with nothing held behaves as it does now, including turning the matrix op under the cursor while Mv is selected.
- `Escape` while a piece is held cancels the drag and stays in the editor. With nothing held it goes to the title screen as now.
- Picking up a piece ends name-field editing, so `T` and `Escape` act on the held piece.

### Other actions while a piece is held

Changing tool, **Test**, **Copy**, **Paste**, **Back** and every HUD control first cancel the drag and then do what they normally do. The piece is at its original position and facing, so Copy and Test see the board as it was before the pickup, Paste replaces it cleanly, and returning from Test shows nothing held. The later left release does nothing.

With one mouse button already held these are not reachable in normal desktop use. The rule keeps the editor consistent if a second press arrives anyway.

### Tests and docs

The UI spec covers, through real input: moving each kind of piece with its state kept; grabbing a non-anchor cell; a one-cell shift onto the piece's own cells; refused drops onto an occupied cell and off the board; a plain click; cancelling by right click and by Escape; turning a held matrix op, both dropped and cancelled; an action taken while holding; and a moved layout surviving Copy and Paste. The README and `docs/testing.md` are updated as listed above.

## What stays the same

- The other palette tools, including placing, thirds-click editing, turning, erasing, and **SRC** / **SRC2** / **SNK** relocating when placed again.
- The HUD, matrices, op allowlist and name field, apart from losing name focus on pickup.
- The serialized puzzle format and the behaviour of Copy, Paste, Test and Back.
- The game scene and its **Mv** tool, and the web controls.
- No whole-layout shift, tile swapping, drag-off-to-delete, undo or new keyboard shortcut.

## Open questions

None. Decided with the user: drag and drop; a plain click does nothing; an invalid drop snaps back with a red preview; Move covers any single placed piece and not the layout as a whole.
