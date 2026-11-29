-- Editor, through real input: Test is blocked until the board has a sink and at
-- least one source (SRC or SRC2). A blocked click says what is missing, the
-- state follows the board, and Copy is never blocked.

local BOTH      = "Place a source and a sink first"
local NO_SOURCE = "Place a source first"
local NO_SINK   = "Place a sink first"

local function add(steps, ...)
    for _, s in ipairs({ ... }) do steps[#steps + 1] = s end
end

local function spec(name, ...)
    local steps = { { click_button = "Editor" } }
    for _, group in ipairs({ ... }) do add(steps, unpack(group)) end
    return { name = name, given = { solved = {} }, steps = steps }
end

local function pick(tool) return { click_button = { id = "editor:pal:" .. tool } } end
local function press_button(id) return { click_button = { id = "editor:" .. id } } end
local function place(tool, x, y) return { pick(tool), { click_cell = { x, y } } } end
local function tile(x, y, kind, index)
    return { assert_tile = { x = x, y = y, kind = kind, index = index } }
end

local function test_is(enabled)
    return { { assert_button = { id = "editor:test", enabled = enabled } } }
end

-- Clicks the dimmed button (click_button refuses disabled elements).
local function blocked(message)
    return {
        { assert_button = { id = "editor:test", enabled = false } },
        { click = { 1118, 690 } },
        { assert_text = "PUZZLE EDITOR" },
        { assert_text = message },
    }
end

local function starts()
    return {
        { assert_button = { id = "editor:test", enabled = true } },
        press_button("test"),
        { assert_text = "INPUT" },
        { assert_no_text = "PUZZLE EDITOR" },
        { assert_button = { id = "cmd:run", visible = true } },
    }
end

local function menu()
    return {
        { click_button = { id = "cmd:menu" } },
        { assert_text = "PUZZLE EDITOR" },
    }
end

-- A pasted definition; `extra` holds the source, sink and locked fields.
local function paste(extra)
    return {
        { set_clipboard = "return { " .. extra .. [[
            input  = { rows=2, cols=2, values={ {1,0},{0,1} } },
            target = { rows=2, cols=2, values={ {1,0},{0,1} } },
        }]] },
        press_button("paste"),
        { assert_no_text = "Parse error" },
    }
end

local function ready()
    return {
        pick("source"), { click_cell = { 2, 2 } },
        pick("sink"), { click_cell = { 8, 8 } },
        { assert_button = { id = "editor:test", enabled = true } },
    }
end

return {
    spec("empty board: Test is blocked and the message fades",
        blocked(BOTH),
        { { wait = 150 },
          { assert_no_text = BOTH },
          { assert_text = "PUZZLE EDITOR" } }),

    spec("sink only: Test asks for a source",
        place("sink", 8, 8),
        blocked(NO_SOURCE)),

    spec("SRC only asks for a sink; placing it lets Test start",
        place("source", 2, 2),
        blocked(NO_SINK),
        place("sink", 8, 8),
        starts(),
        menu(),
        test_is(true)),

    spec("sink and SRC2 only: Test starts with Source 1 added",
        place("source2", 2, 1),
        place("sink", 10, 10),
        starts(),
        { { assert_matrices = {
              { x = 4, y = 1, values = { { 1, 0 }, { 0, 1 } } },
              { x = 2, y = 1, values = { { 1, 0 }, { 0, 1 } } },
          } } }),

    spec("sink and both sources: Test starts",
        place("source", 2, 2),
        place("source2", 2, 5),
        place("sink", 8, 8),
        starts(),
        { { assert_matrices = {
              { x = 2, y = 2, values = { { 1, 0 }, { 0, 1 } } },
              { x = 2, y = 5, values = { { 1, 0 }, { 0, 1 } } },
          } } }),

    spec("erasing the sink with the eraser disables Test",
        ready(),
        place("erase", 8, 8),
        { tile(8, 8) },
        blocked(NO_SINK)),

    spec("right-clicking the sink away disables Test, placing it again enables it",
        ready(),
        { { right_click_cell = { 8, 8 } }, tile(8, 8) },
        blocked(NO_SINK),
        { { click_cell = { 6, 6 } }, tile(6, 6, "sink") },
        test_is(true)),

    spec("erasing the only source with the eraser disables Test",
        ready(),
        place("erase", 2, 2),
        { tile(2, 2) },
        blocked(NO_SOURCE)),

    spec("right-clicking the only SRC2 away disables Test",
        place("source2", 2, 2),
        place("sink", 8, 8),
        test_is(true),
        { { right_click_cell = { 3, 3 } }, tile(2, 2) },
        blocked(NO_SOURCE)),

    spec("with both sources, erasing one leaves Test enabled",
        ready(),
        place("source2", 2, 5),
        { { right_click_cell = { 2, 2 } }, tile(2, 2) },
        test_is(true),
        place("source", 2, 2),
        place("erase", 2, 5),
        { tile(2, 5) },
        test_is(true),
        { { click_cell = { 2, 2 } }, tile(2, 2) },
        blocked(NO_SOURCE)),

    spec("a source removed by resizing its input disables Test",
        place("source", 9, 9),
        place("sink", 2, 2),
        test_is(true),
        { press_button("input_rows_inc"), tile(9, 9) },
        blocked(NO_SOURCE)),

    spec("pasting a definition without source or sink disables Test",
        ready(),
        paste(""),
        { tile(2, 2), tile(8, 8) },
        blocked(BOTH)),

    spec("a pasted sink skipped for a locked op counts as missing",
        paste([[source = { x=2, y=2 }, sink = { x=8, y=8 },
                locked = { { kind="op", op="transpose", x=8, y=8 } },]]),
        { tile(2, 2, "source"), tile(8, 8, "op") },
        blocked(NO_SINK)),

    spec("a pasted source skipped for a locked op counts as missing",
        paste([[source = { x=2, y=2 }, sink = { x=8, y=8 },
                locked = { { kind="op", op="transpose", x=3, y=3 } },]]),
        { tile(2, 2), tile(3, 3, "op"), tile(8, 8, "sink") },
        blocked(NO_SOURCE)),

    spec("Copy is never blocked and its draft pastes ready to Test",
        test_is(false),
        { press_button("copy"),
          { assert_text = "Copied!" },
          press_button("paste"),
          tile(1, 1, "source"),
          tile(10, 10, "sink") },
        starts()),

    spec("Copy and the blocked Test message replace each other",
        blocked(BOTH),
        { press_button("copy"),
          { assert_text = "Copied!" },
          { assert_no_text = BOTH } },
        blocked(BOTH),
        { { assert_no_text = "Copied!" } }),
}
