-- SzramaRom UI: shared helpers and package state.
-- Lua 5.1 compatible (Mudlet's interpreter).

szui = szui or {}
szui.VERSION = "1.0.1"
szui.PANEL_HEIGHT = 110
szui.PANEL_HEIGHT_COMBAT = 140
szui.SUPPORTS = 'Core.Supports.Set ["Char 1", "Char.Vitals 1", "Char.Status 1", "Room 1"]'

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
