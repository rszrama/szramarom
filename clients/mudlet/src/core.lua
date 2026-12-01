-- SzramaRom UI: shared helpers and package state.
-- Lua 5.1 compatible (Mudlet's interpreter).

szui = szui or {}
szui.VERSION = "1.0.7"
szui.SUPPORTS = 'Core.Supports.Set ["Char 1", "Char.Vitals 1", "Char.Status 1", "Room 1"]'
szui.FONT_FALLBACK = 'Menlo, Monaco, Consolas, "DejaVu Sans Mono", monospace'
szui.FONT_SIZE_FALLBACK = 11
szui.FONT_SIZE_MIN = 11
szui.FONT_SIZE_MAX = 16
szui.LABEL_X = 10
szui.LABEL_WIDTH = 52
szui.LABEL_GAP = 8
szui.GAUGE_X = 70
szui.STATUS_GAP = 12
szui.STATUS_RIGHT = 20
szui.generation = szui.generation or 0
szui.event_ids = szui.event_ids or {}

function szui.num(value, default)
    if type(value) == "number" then
        return value
    end
    if type(value) == "string" then
        local n = tonumber(value)
        if n ~= nil then
            return n
        end
    end
    if default == nil then
        return 0
    end
    return default
end

function szui.str(value, default)
    if type(value) == "string" and value ~= "" then
        return value
    end
    if type(value) == "number" then
        return tostring(value)
    end
    if default == nil then
        return "--"
    end
    return default
end

-- Nil-safe walk: szui.get(gmcp, "Char", "Status", "name")
function szui.get(root, ...)
    local node = root
    local n = select("#", ...)
    local i
    for i = 1, n do
        if type(node) ~= "table" then
            return nil
        end
        node = node[select(i, ...)]
    end
    return node
end

function szui.align_text(value)
    local n = szui.num(value, 0)
    local word
    if n > 350 then
        word = "good"
    elseif n < -350 then
        word = "evil"
    else
        word = "neutral"
    end
    return string.format("%s (%d)", word, n)
end

function szui.char_table(name)
    return szui.get(gmcp, "Char", name) or {}
end

-- Call a Mudlet UI function if it exists; return nil on error or a missing API.
function szui.call_ui(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, result = pcall(fn, ...)
    if ok then
        return result
    end
    return nil
end

function szui.window_width()
    local w = szui.call_ui(getMainWindowSize)
    if type(w) ~= "number" or w < 200 then
        return 1024
    end
    return w
end

function szui.widget_name(part)
    return string.format(
        "szui_%s_%d_%s",
        (szui.VERSION or "0"):gsub("%.", ""),
        szui.generation or 1,
        part
    )
end

function szui.read_console_font()
    local name = szui.call_ui(getFont, "main")
    if type(name) ~= "string" or name == "" then
        name = szui.call_ui(getFont)
    end
    if type(name) ~= "string" or name == "" then
        name = nil
    end

    local size = szui.call_ui(getFontSize, "main")
    if type(size) ~= "number" then
        size = szui.call_ui(getFontSize)
    end
    -- Use the console size as-is so the panel matches the main text.
    if type(size) == "number" and size > 0 then
        size = math.floor(size + 0.5)
    else
        size = szui.FONT_SIZE_FALLBACK
    end
    if size < szui.FONT_SIZE_MIN then
        size = szui.FONT_SIZE_MIN
    end
    if size > szui.FONT_SIZE_MAX then
        size = szui.FONT_SIZE_MAX
    end

    szui.font_name = name
    szui.font_size = size
    szui.update_metrics()
    return name, size
end

function szui.font_family_css()
    local fallback = szui.FONT_FALLBACK
    local name = szui.font_name
    if type(name) ~= "string" or name == "" then
        return fallback
    end
    local safe = name:gsub('"', "")
    return '"' .. safe .. '", ' .. fallback
end

function szui.font_size_css()
    return tostring(szui.font_size or szui.FONT_SIZE_FALLBACK) .. "pt"
end

function szui.font_css()
    return string.format(
        "font-family: %s; font-size: %s;",
        szui.font_family_css(),
        szui.font_size_css()
    )
end

function szui.update_metrics()
    local pt = szui.font_size or szui.FONT_SIZE_FALLBACK
    local gh = pt + 14
    if gh < 26 then
        gh = 26
    end
    if gh > 40 then
        gh = 40
    end
    szui.GAUGE_HEIGHT = gh
    szui.GAUGE_GAP = 6
    szui.PANEL_PAD_TOP = 8
    szui.PANEL_PAD_BOTTOM = 10
    -- Bar row pitch stays tied to the gauges. Status lines use a tighter,
    -- independent pitch (~1.25x the original tight ~24px, ~28-30px at 11pt).
    szui.ROW_PITCH = gh + szui.GAUGE_GAP
    local pitch = math.floor(pt * 2.7 + 0.5)
    if pitch < 28 then
        pitch = 28
    end
    if pitch > 40 then
        pitch = 40
    end
    szui.STATUS_PITCH = pitch
    local lh = pitch - 2
    if lh < pt + 10 then
        lh = pt + 10
    end
    szui.STATUS_LINE_HEIGHT = lh
    szui.STATUS_LINE_COUNT = 4
    szui.STATUS_LINE_COUNT_COMBAT = 5
    local bar3 = (3 * gh) + (2 * szui.GAUGE_GAP)
    local bar4 = (4 * gh) + (3 * szui.GAUGE_GAP)
    local st4 = (3 * pitch) + lh
    local st5 = (4 * pitch) + lh
    local taller
    if bar3 > st4 then
        taller = bar3
    else
        taller = st4
    end
    szui.PANEL_HEIGHT = szui.PANEL_PAD_TOP + taller + szui.PANEL_PAD_BOTTOM
    szui.COMBAT_Y = szui.PANEL_PAD_TOP + (3 * szui.ROW_PITCH)
    if bar4 > st5 then
        taller = bar4
    else
        taller = st5
    end
    szui.PANEL_HEIGHT_COMBAT = szui.PANEL_PAD_TOP + taller + szui.PANEL_PAD_BOTTOM

    -- Explicit pixel geometry from a container anchored at x=0.
    -- Label column just wide enough for "Moves" plus an 8px gap (~70px),
    -- bars ~35% of the window, status ending 20px short of the right edge.
    szui.LABEL_X = 10
    szui.LABEL_WIDTH = 52
    szui.LABEL_GAP = 8
    szui.GAUGE_X = szui.LABEL_X + szui.LABEL_WIDTH + szui.LABEL_GAP
    szui.STATUS_GAP = 12
    szui.STATUS_RIGHT = 20
    local mw = szui.window_width()
    local gw = math.floor(mw * 0.35)
    if gw < 120 then
        gw = 120
    end
    szui.GAUGE_WIDTH = gw
    szui.STATUS_X = szui.GAUGE_X + gw + szui.STATUS_GAP
    local sw = mw - szui.STATUS_X - szui.STATUS_RIGHT
    if sw < 100 then
        sw = 100
    end
    szui.STATUS_WIDTH = sw
end


function szui.bar_stack_height(fighting)
    local n = 3
    if fighting then
        n = 4
    end
    local gh = szui.GAUGE_HEIGHT or 26
    local gap = szui.GAUGE_GAP or 6
    return n * gh + (n - 1) * gap
end

function szui.status_block_height(nlines)
    nlines = nlines or szui.STATUS_LINE_COUNT or 4
    local pitch = szui.STATUS_PITCH or 30
    local lh = szui.STATUS_LINE_HEIGHT or pitch
    if nlines < 1 then
        return 0
    end
    return (nlines - 1) * pitch + lh
end

-- Vertically center the status block in the panel; pitch is independent
-- of the bar row pitch.
function szui.status_line_y(index)
    local n = szui.STATUS_LINE_COUNT or 4
    if szui.fighting then
        n = szui.STATUS_LINE_COUNT_COMBAT or 5
    end
    local block = szui.status_block_height(n)
    local height = szui.PANEL_HEIGHT
    if szui.fighting then
        height = szui.PANEL_HEIGHT_COMBAT
    end
    local top = szui.PANEL_PAD_TOP or 8
    local bottom = szui.PANEL_PAD_BOTTOM or 10
    local inner = (height or 0) - top - bottom
    local start = top
    if inner > block then
        start = top + math.floor((inner - block) / 2)
    end
    return start + (index - 1) * (szui.STATUS_PITCH or 30)
end

szui.read_console_font()
