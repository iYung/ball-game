-- The editor's Mv mode through real input: dragging every kind of piece with its
-- state kept, grabbing any cell, refused drops, the drop preview, plain clicks,
-- cancelling, T on a held piece, other actions while holding, and Copy / Paste.
--
-- The pasted board (S = source, M = matrix_add, left operand first):
--   (1..2,1..2) S1   (5..6,1..2) S2   (9,1) sink
--   (1,5) gap   (3,5) pusher C   (5,5) x-4   (7,5) +5 on the left edge
--   (3,7) M "L", (3,8) M "R" (facing bottom)

local IN1 = { { 1, 2 }, { 3, 4 } }
local IN2 = { { 5, 6 }, { 7, 8 } }

local BOARD = [[return {
    name   = "Move Board",
    grid_w = 10, grid_h = 10,
    source = { x=1, y=1 },
    source2 = { x=5, y=1 },
    sink   = { x=9, y=1 },
    locked = {
        { kind="pusher", x=3, y=5, id=3 },
        { kind="op", op="scalar_mul", x=5, y=5, params={scalar=-4} },
        { kind="op", op="edge_add", x=7, y=5, params={edge="left", scalar=5} },
        { kind="op", op="matrix_add", x=3, y=7, params={facing="bottom"} },
    },
    gaps   = {
        {x=1,y=5},
    },
    input  = { rows=2, cols=2, values={ {1,2}, {3,4} } },
    input2 = { rows=2, cols=2, values={ {5,6}, {7,8} } },
    target = { rows=2, cols=2, values={ {1,0}, {0,1} } },
}]]

-- A different board, pasted while a piece of the first one is held.
local OTHER = [[return {
    name   = "Other Board",
    grid_w = 10, grid_h = 10,
    source = { x=8, y=8 },
    sink   = { x=1, y=10 },
    locked = {
        { kind="op", op="scalar_add", x=5, y=5, params={scalar=7} },
    },
    input  = { rows=1, cols=1, values={ {1} } },
    target = { rows=1, cols=1, values={ {1} } },
}]]

-- Step helpers ---------------------------------------------------------------

local function at(x, y) return { cell = { x, y } } end
local function pal(id) return { id = "editor:pal:" .. id } end
local function button(id) return { click_button = { id = "editor:" .. id } } end
local function pick(id) return { click_button = pal(id) } end
local function selected(id, value)
    return { assert_button = { id = "editor:pal:" .. id, selected = value } }
end
local function labelled(text) return { assert_button = { label = text } } end

local function drag(x1, y1, x2, y2) return { drag = { from = at(x1, y1), to = at(x2, y2) } } end
local function down(x, y) return { mouse_down = at(x, y) } end
local function up(x, y) return { mouse_up = at(x, y) } end
local function hover(x, y) return { hover_button = at(x, y) } end
local up_off_grid = { mouse_up = pal("move") }

local function click(x, y, part) return { click_cell = { x, y, part = part } } end
local function erase(x, y) return { right_click_cell = { x, y } } end
local function key(k) return { press = k } end
local function text(s) return { assert_text = s } end
local function no_text(s) return { assert_no_text = s } end

local function empty(...)
    local out = {}
    for _, c in ipairs({ ... }) do out[#out + 1] = { assert_tile = { x = c[1], y = c[2] } } end
    return out
end

local function is(x, y, kind, fields)
    local t = { x = x, y = y, kind = kind }
    for k, v in pairs(fields or {}) do t[k] = v end
    return { assert_tile = t }
end

-- All four cells of a 2x2 source anchored at (x,y).
local function source(x, y, index)
    return {
        is(x, y, "source", { index = index }),     is(x + 1, y, "source", { index = index }),
        is(x, y + 1, "source", { index = index }), is(x + 1, y + 1, "source", { index = index }),
    }
end

local function sink(x, y) return is(x, y, "sink") end
local function gap(x, y) return is(x, y, "gap") end
local function pusher(x, y) return is(x, y, "pusher") end
local function scalar(x, y) return is(x, y, "op", { op = "scalar_mul", scalar = -4 }) end
local function edge(x, y) return is(x, y, "op", { op = "edge_add", scalar = 5, edge = "left" }) end

-- The matrix_add tile by its two cells: left operand, then right operand.
local function matrix(lx, ly, rx, ry, facing)
    local fields = { op = "matrix_add", facing = facing }
    return { is(lx, ly, "op", fields), is(rx, ry, "op", fields) }
end

-- Every piece where the pasted board puts it.
local function original()
    return {
        source(1, 1, 1), source(5, 1, 2), sink(9, 1), gap(1, 5), pusher(3, 5),
        scalar(5, 5), edge(7, 5), matrix(3, 7, 3, 8, "bottom"),
    }
end

-- One drag per piece, all onto free cells, and the board they leave behind.
local function move_all()
    return {
        drag(1, 1, 1, 3),
        drag(5, 1, 8, 2),
        drag(9, 1, 10, 7),
        drag(1, 5, 1, 7),
        drag(3, 5, 5, 7),
        drag(5, 5, 7, 7),
        drag(7, 5, 9, 7),
        drag(3, 7, 5, 9),
    }
end

local function moved()
    return {
        source(1, 3, 1), source(8, 2, 2), sink(10, 7), gap(1, 7), pusher(5, 7),
        scalar(7, 7), edge(9, 7), matrix(5, 9, 5, 10, "bottom"),
        empty({ 1, 1 }, { 2, 2 }, { 5, 1 }, { 6, 2 }, { 9, 1 }, { 1, 5 }, { 3, 5 },
            { 5, 5 }, { 7, 5 }, { 3, 7 }, { 3, 8 }),
    }
end

-- Appends `list` to `out`, splicing nested step lists.
local function flatten(list, out)
    for _, s in ipairs(list) do
        if #s > 0 then flatten(s, out) else out[#out + 1] = s end
    end
    return out
end

local specs = {}

-- Every spec opens the editor, pastes BOARD and selects Mv.
local function spec(name, steps)
    specs[#specs + 1] = {
        name  = name,
        given = { solved = {} },
        steps = flatten({
            { click_button = "Editor" },
            { set_clipboard = BOARD },
            button("paste"),
            pick("move"),
            steps,
        }, {}),
    }
end

-- Specs ----------------------------------------------------------------------

spec("the Mv button is selected like any other tool", {
    { assert_button = { label = "Mv" } },
    selected("move", true),
    pick("gap"),
    selected("gap", true),
    selected("move", false),
    pick("erase"),
    selected("move", false),
    { click_button = "Mv" },
    selected("move", true),
    selected("erase", false),
    selected("gap", false),
    selected("source", false),
    selected("pusher", false),
    selected("matrix_add", false),
    original(),
})

spec("every kind of piece moves with its state kept, also into Test", {
    original(),
    move_all(),
    moved(),
    text("SRC 1"),
    text("SRC 2"),
    button("test"),
    { assert_button = { id = "psel:C", visible = true } },
    { assert_button = { id = "psel:A", visible = false } },
    { assert_matrices = { { x = 1, y = 3, values = IN1 }, { x = 8, y = 2, values = IN2 } } },
    moved(),
    { click_button = { id = "cmd:menu" } },
    text("PUZZLE EDITOR"),
    selected("move", true),
    hover(4, 6),
    no_text("L M+"),
    up(4, 6),
    empty({ 4, 6 }),
    moved(),
})

spec("the grabbed cell lands on the release cell", {
    drag(2, 2, 4, 4),                            -- source 1 by its lower-right cell
    source(3, 3, 1),
    empty({ 1, 1 }, { 2, 1 }, { 1, 2 }, { 2, 2 }, { 5, 4 }),
    drag(6, 1, 9, 3),                            -- source 2 by its upper-right cell
    source(8, 3, 2),
    empty({ 5, 1 }, { 6, 2 }),
    drag(3, 8, 6, 9),                            -- matrix op by its right operand
    matrix(6, 8, 6, 9, "bottom"),
    empty({ 3, 7 }, { 3, 8 }, { 6, 10 }),
})

spec("a source and a matrix op shift one cell onto their own cells", {
    drag(1, 1, 2, 1),
    source(2, 1, 1),
    empty({ 1, 1 }, { 1, 2 }),
    drag(3, 2, 2, 2),                            -- and back
    source(1, 1, 1),
    empty({ 3, 1 }, { 3, 2 }),
    drag(2, 2, 3, 3),                            -- diagonally
    source(2, 2, 1),
    empty({ 1, 1 }, { 2, 1 }, { 3, 1 }, { 1, 2 }),
    drag(3, 7, 3, 8),                            -- left operand onto the right one's cell
    matrix(3, 8, 3, 9, "bottom"),
    empty({ 3, 7 }),
    drag(3, 9, 3, 8),                            -- right operand onto the left one's cell
    matrix(3, 7, 3, 8, "bottom"),
    empty({ 3, 9 }),
})

spec("refused drops leave every piece where it was", {
    -- Onto an occupied cell.
    drag(9, 1, 1, 5),                            -- sink onto the gap
    drag(1, 5, 3, 5),                            -- gap onto the pusher
    drag(3, 5, 3, 8),                            -- pusher onto the matrix op's right cell
    drag(5, 5, 7, 5),                            -- op onto op
    drag(7, 5, 6, 2),                            -- op onto a source's ref cell
    drag(1, 1, 4, 1),                            -- source onto the other source
    drag(5, 1, 6, 4),                            -- source over one occupied cell (7,5)
    drag(3, 7, 3, 5),                            -- matrix op: left operand occupied
    drag(3, 7, 3, 4),                            -- matrix op: right operand occupied
    original(),
    empty({ 4, 1 }, { 4, 2 }, { 6, 4 }, { 7, 4 }, { 6, 5 }, { 3, 4 }),
    -- Partly off the board.
    drag(1, 1, 10, 10),
    drag(5, 1, 10, 3),
    drag(2, 2, 1, 4),                            -- the anchor would be off the board
    drag(3, 7, 3, 10),
    drag(3, 8, 2, 1),
    original(),
    empty({ 10, 10 }, { 10, 3 }, { 10, 4 }, { 1, 4 }, { 3, 10 }),
    -- Released off the grid, on a button and on empty space.
    down(1, 1), up_off_grid,
    down(9, 1), up_off_grid,
    down(3, 7), { mouse_up = { id = "editor:name" } },
    original(),
    selected("move", true),
    down(5, 5),
    { move_mouse = { 40, 300 } },                -- left of the grid: nothing there
    text("PUZZLE EDITOR"),
    up_off_grid,
    original(),
    -- Nothing is left held.
    hover(9, 9), up(9, 9),
    empty({ 9, 9 }),
    original(),
})

spec("the drop preview covers the footprint on the board", {
    no_text("L M+"),
    no_text("R M+"),
    down(3, 7),
    hover(9, 9),                                 -- valid
    text("L M+"),
    text("R M+"),
    matrix(3, 7, 3, 8, "bottom"),
    empty({ 9, 9 }, { 9, 10 }),
    hover(7, 5),                                 -- occupied
    text("L M+"),
    text("R M+"),
    hover(6, 10),                                -- right operand off the board
    text("L M+"),
    no_text("R M+"),
    { hover_button = pal("move") },              -- off the grid: no preview
    no_text("L M+"),
    no_text("R M+"),
    up_off_grid,
    original(),
    -- Every other kind, over free, occupied and (for a source) partly off cells.
    down(1, 1), hover(8, 8), text("SRC 1"), text("SRC 2"), hover(10, 10), hover(5, 5),
    source(1, 1, 1), up_off_grid,
    down(6, 2), hover(9, 9), hover(1, 1), up_off_grid,
    down(9, 1), hover(9, 9), text("SINK"), hover(1, 5), up_off_grid,
    down(1, 5), hover(9, 9), text("×"), hover(9, 1), up_off_grid,
    down(3, 5), hover(9, 9), text("C"), hover(5, 5), up_off_grid,
    down(5, 5), hover(9, 9), text("x-4"), hover(7, 5), up_off_grid,
    down(7, 5), hover(9, 9), text("+5"), hover(5, 5), up_off_grid,
    original(),
    -- A lone source is previewed without a number.
    erase(5, 1),
    down(1, 1), hover(8, 8), text("SRC"), no_text("SRC 1"), up(8, 8),
    is(8, 8, "source"), is(9, 9, "source"),
    empty({ 1, 1 }, { 2, 2 }),
})

spec("a plain click changes nothing", {
    click(5, 5, "left"),
    click(5, 5, "right"),
    click(5, 5),
    click(7, 5),
    click(7, 5, "left"),
    click(7, 5, "right"),
    click(3, 7),
    click(3, 8),
    click(3, 7, "left"),
    click(3, 8, "right"),
    click(1, 1),
    click(6, 2),
    click(9, 1),
    click(1, 5),
    click(3, 5),
    original(),
    -- Empty cells: nothing is placed or picked up.
    click(9, 9),
    empty({ 9, 9 }),
    down(9, 9),
    up(4, 4),
    empty({ 9, 9 }, { 4, 4 }),
    down(9, 9),
    up(5, 5),
    down(4, 4),
    hover(3, 7),
    no_text("R M+"),
    up(8, 8),
    empty({ 4, 4 }, { 8, 8 }),
    original(),
})

spec("a right click cancels a held piece without erasing", {
    down(5, 5),
    erase(7, 5),                                 -- on another piece
    up(9, 9),
    empty({ 9, 9 }),
    original(),
    down(1, 1),
    erase(1, 1),                                 -- on the held piece
    up(9, 9),
    empty({ 9, 9 }, { 10, 10 }),
    original(),
    down(3, 7),
    erase(9, 9),                                 -- on empty space
    up(9, 9),
    empty({ 9, 9 }, { 9, 10 }),
    original(),
    down(3, 7),
    { right_click_button = { id = "editor:test" } },   -- on the HUD or bar
    text("PUZZLE EDITOR"),
    up(9, 9),
    down(5, 5),
    { right_click_button = pal("erase") },
    selected("move", true),
    up(9, 9),
    empty({ 9, 9 }),
    original(),
    -- With nothing held, a right click still erases.
    erase(7, 5),
    empty({ 7, 5 }),
    erase(3, 8),
    empty({ 3, 7 }, { 3, 8 }),
    erase(2, 2),
    empty({ 1, 1 }, { 2, 1 }, { 1, 2 }, { 2, 2 }),
})

spec("Escape cancels a held piece, then leaves the editor", {
    down(5, 5),
    hover(9, 9),
    key("escape"),
    text("PUZZLE EDITOR"),
    up(9, 9),
    empty({ 9, 9 }),
    original(),
    down(3, 8),
    key("t"),
    key("escape"),
    hover(9, 9),
    no_text("R M+"),
    up(9, 9),
    empty({ 9, 9 }, { 10, 9 }),
    original(),
    key("escape"),
    { assert_button = { id = "start:play", visible = true } },
    no_text("PUZZLE EDITOR"),
})

spec("T turns a held matrix op, applied only by a valid drop", {
    labelled("M+>"),
    -- Held by the right operand: it stays under the cursor after the turn.
    down(3, 8),
    key("t"),                                    -- bottom -> left
    hover(7, 9),
    text("L M+"),
    text("R M+"),
    matrix(3, 7, 3, 8, "bottom"),
    empty({ 7, 9 }, { 8, 9 }),
    up(7, 9),
    matrix(8, 9, 7, 9, "left"),
    empty({ 3, 7 }, { 3, 8 }, { 6, 9 }, { 7, 8 }, { 7, 10 }),
    labelled("M+>"),                             -- the tool did not turn
    -- Cancelled by right click: the original facing.
    down(7, 9),
    key("t"),                                    -- left -> top
    erase(2, 9),
    up(2, 9),
    matrix(8, 9, 7, 9, "left"),
    empty({ 2, 9 }, { 2, 8 }),
    -- Released off the grid.
    down(8, 9),
    key("t"),
    { hover_button = pal("move") },
    no_text("L M+"),
    no_text("R M+"),
    up_off_grid,
    matrix(8, 9, 7, 9, "left"),
    -- Released with the partner off the board.
    down(8, 9),
    key("t"),                                    -- top
    key("t"),                                    -- right
    hover(10, 4),
    text("L M+"),
    no_text("R M+"),
    up(10, 4),
    matrix(8, 9, 7, 9, "left"),
    empty({ 10, 4 }),
    -- Released with the partner on another piece.
    down(8, 9),
    key("t"),                                    -- top: partner above the anchor
    hover(7, 6),
    text("R M+"),
    up(7, 6),
    matrix(8, 9, 7, 9, "left"),
    edge(7, 5),
    empty({ 7, 6 }),
    -- T then release without moving applies the turn when it fits.
    down(8, 9),
    key("t"),                                    -- top
    up(8, 9),
    matrix(8, 9, 8, 8, "top"),
    empty({ 7, 9 }),
    -- Four turns come back round.
    down(8, 9),
    key("t"), key("t"), key("t"), key("t"),
    up(8, 9),
    matrix(8, 9, 8, 8, "top"),
})

spec("T turned into an orientation that does not fit keeps the facing", {
    drag(3, 7, 10, 7),
    matrix(10, 7, 10, 8, "bottom"),
    down(10, 7),
    key("t"),
    key("t"),
    key("t"),                                    -- right: off the board
    up(10, 7),
    matrix(10, 7, 10, 8, "bottom"),
    empty({ 10, 6 }, { 9, 7 }),
})

spec("T does nothing to other held pieces, and turns a tile when nothing is held", {
    labelled("M+>"),
    labelled("Mx>"),
    down(5, 5),
    hover(3, 7),                                 -- cursor over a matrix op
    key("t"),
    matrix(3, 7, 3, 8, "bottom"),
    labelled("M+>"),
    labelled("Mx>"),
    { hover_button = pal("matrix_add") },
    key("t"),
    labelled("M+>"),
    up_off_grid,
    original(),
    down(1, 1), hover(3, 8), key("t"), up_off_grid,
    down(3, 5), hover(3, 7), key("t"), up_off_grid,
    original(),
    labelled("M+>"),
    labelled("Mx>"),
    selected("move", true),
    -- Nothing held: T turns the matrix op under the cursor.
    hover(3, 8),
    key("t"),
    matrix(3, 7, 2, 7, "left"),
    empty({ 3, 8 }),
    labelled("M+>"),
    selected("move", true),
})

spec("picking up a piece ends name editing", {
    labelled("Move Board"),
    button("name"),
    { text_input = "!" },
    labelled("Move Board!"),
    down(3, 7),
    key("t"),                                    -- left
    hover(8, 8),
    text("R M+"),
    up(8, 8),
    matrix(8, 8, 7, 8, "left"),
    { text_input = "z" },
    labelled("Move Board!"),
    no_text("Move Board!z"),
    -- Escape after a pickup cancels the drag; the next one leaves the editor.
    button("name"),
    down(8, 8),
    key("escape"),
    up(9, 9),
    matrix(8, 8, 7, 8, "left"),
    { text_input = "z" },
    labelled("Move Board!"),
    key("escape"),
    { assert_button = { id = "start:play", visible = true } },
})

spec("changing tool, Copy and HUD controls cancel the drag first", {
    -- Another tool.
    down(5, 5),
    pick("gap"),
    selected("gap", true),
    up(9, 9),
    empty({ 9, 9 }),
    original(),
    pick("move"),
    -- Copy sees the board as it was before the pickup.
    down(3, 8),
    key("t"),
    hover(9, 9),
    button("copy"),
    text("Copied!"),
    up(9, 9),
    empty({ 9, 9 }, { 10, 9 }),
    original(),
    erase(3, 7),
    empty({ 3, 7 }, { 3, 8 }),
    button("paste"),
    original(),
    -- An op toggle.
    down(5, 5),
    button("allow:transpose"),
    { assert_button = { id = "editor:allow:transpose", selected = true } },
    up(9, 9),
    empty({ 9, 9 }),
    original(),
    -- Resizing the input of the held source refits it where it was.
    down(1, 1),
    button("input_rows_inc"),
    up(9, 8),
    source(1, 1, 1),
    is(1, 3, "source", { index = 1 }),
    is(2, 3, "source", { index = 1 }),
    empty({ 9, 8 }, { 10, 9 }),
    drag(2, 3, 10, 4),                           -- the new footprint moves as one
    is(9, 2, "source", { index = 1 }),
    is(10, 4, "source", { index = 1 }),
    empty({ 1, 1 }, { 2, 3 }, { 9, 5 }),
})

spec("Test cancels the drag and returns with nothing held", {
    down(3, 8),
    key("t"),
    button("test"),
    { assert_button = { id = "psel:C", visible = true } },
    original(),
    { click_button = { id = "cmd:menu" } },
    text("PUZZLE EDITOR"),
    hover(9, 9),
    no_text("L M+"),
    no_text("R M+"),
    up(9, 9),
    empty({ 9, 9 }, { 8, 9 }, { 9, 10 }),
    original(),
})

spec("Paste while holding replaces the board cleanly", {
    down(5, 5),
    { set_clipboard = OTHER },
    button("paste"),
    labelled("Other Board"),
    up(9, 5),
    is(5, 5, "op", { op = "scalar_add", scalar = 7 }),
    is(8, 8, "source"),
    sink(1, 10),
    empty({ 9, 5 }, { 1, 1 }, { 5, 1 }, { 9, 1 }, { 1, 5 }, { 3, 5 }, { 7, 5 },
        { 3, 7 }, { 3, 8 }),
})

spec("Back while holding goes to the title screen", {
    down(5, 5),
    button("back"),
    { assert_button = { id = "start:play", visible = true } },
    no_text("PUZZLE EDITOR"),
})

spec("a moved layout survives Copy and Paste", {
    move_all(),
    button("copy"),
    text("Copied!"),
    erase(1, 3), erase(8, 2), erase(10, 7), erase(1, 7),
    erase(5, 7), erase(7, 7), erase(9, 7), erase(5, 9),
    empty({ 1, 3 }, { 8, 2 }, { 10, 7 }, { 1, 7 }, { 5, 7 }, { 7, 7 }, { 9, 7 },
        { 5, 9 }, { 5, 10 }),
    button("paste"),
    moved(),
    button("test"),
    { assert_button = { id = "psel:C", visible = true } },
    { assert_button = { id = "psel:A", visible = false } },
    { assert_matrices = { { x = 1, y = 3, values = IN1 }, { x = 8, y = 2, values = IN2 } } },
    moved(),
})

return specs
