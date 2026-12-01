-- SzramaRom UI: shared helpers and package state.
-- Lua 5.1 compatible (Mudlet's interpreter).

szui = szui or {}
szui.VERSION = "1.0.3"
szui.SUPPORTS = 'Core.Supports.Set ["Char 1", "Char.Vitals 1", "Char.Status 1", "Room 1"]'
szui.FONT_FALLBACK = 'Menlo, Monaco, Consolas, "DejaVu Sans Mono", monospace'
szui.FONT_SIZE_FALLBACK = 11
szui.FONT_SIZE_MIN = 11
szui.FONT_SIZE_MAX = 16
szui.LABEL_X = 6
szui.LABEL_GAP = 6
szui.STATUS_GAP = 8
szui.GAUGE_WIDTH = "33%"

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
    -- top + 3 gauges + 2 gaps + bottom; no reserved empty combat strip
    szui.PANEL_HEIGHT = szui.PANEL_PAD_TOP + (3 * gh) + (2 * szui.GAUGE_GAP)
        + szui.PANEL_PAD_BOTTOM
    szui.COMBAT_Y = szui.PANEL_PAD_TOP + (3 * gh) + (3 * szui.GAUGE_GAP)
    szui.PANEL_HEIGHT_COMBAT = szui.COMBAT_Y + gh + szui.PANEL_PAD_BOTTOM

    -- Tight left column sized to ~6 monospace characters, then the bars.
    szui.LABEL_X = 6
    local lw = (pt * 5) + 8
    if lw < 52 then
        lw = 52
    end
    if lw > 80 then
        lw = 80
    end
    szui.LABEL_WIDTH = lw
    szui.LABEL_GAP = 6
    szui.GAUGE_X = szui.LABEL_X + szui.LABEL_WIDTH + szui.LABEL_GAP
    szui.GAUGE_WIDTH = "33%"
    szui.STATUS_GAP = 8
    szui.STATUS_X = string.format(
        "%dpx + %s + %dpx",
        szui.GAUGE_X,
        szui.GAUGE_WIDTH,
        szui.STATUS_GAP
    )
    szui.STATUS_WIDTH = string.format(
        "100%% - %dpx - %s - %dpx",
        szui.GAUGE_X,
        szui.GAUGE_WIDTH,
        szui.STATUS_GAP + 8
    )
end

szui.read_console_font()
