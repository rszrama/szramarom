-- SzramaRom UI: GMCP handshake and event-handler registration.
--
-- "Char 1" enables Char.Vitals/Status/Base (server parent-prefix match).
-- "Room 1" enables Room.Info so Mudlet's Generic Mapper keeps working.
-- Core.Supports.Set replaces the per-connection list, so Room is included
-- on purpose; do not drop it if you edit this string.
--
-- Handlers are registered in Lua with registerAnonymousEventHandler so a
-- package reload or szui.reset can drop the previous generation and attach
-- a new one. IDs are stored on szui.event_ids; unregister clears that list
-- *before* killing so a nested teardown cannot kill IDs just registered.

function szui.handshake()
    if type(sendGMCP) ~= "function" then
        return
    end
    sendGMCP(string.format(
        'Core.Hello { "client": "SzramaRom-UI", "version": "%s" }',
        szui.VERSION or "0"
    ))
    sendGMCP(szui.SUPPORTS)
end

function szui.unregister_handlers()
    -- Clear the list first so a re-entrant destroy cannot see new IDs.
    local ids = szui.event_ids
    szui.event_ids = {}
    if type(ids) ~= "table" then
        return
    end
    local i
    for i = 1, #ids do
        if type(killAnonymousEventHandler) == "function" then
            pcall(killAnonymousEventHandler, ids[i])
        end
    end
end

-- Backward-compatible alias used by destroy().
function szui.kill_event_handlers()
    szui.unregister_handlers()
end

function szui.register_handlers()
    -- Drop the previous generation, then fill a fresh event_ids list.
    szui.unregister_handlers()
    if type(registerAnonymousEventHandler) ~= "function" then
        return
    end
    local function add(event, cb)
        local ok, id = pcall(registerAnonymousEventHandler, event, cb)
        if ok and id ~= nil and id ~= false then
            szui.event_ids[#szui.event_ids + 1] = id
        end
    end
    add("gmcp.Char.Vitals", function()
        if szui.update_vitals then
            szui.update_vitals()
        end
    end)
    add("gmcp.Char.Status", function()
        if szui.update_status then
            szui.update_status()
        end
    end)
    add("gmcp.Char.Base", function()
        if szui.update_base then
            szui.update_base()
        end
    end)
    add("sysConnectionEvent", function(...)
        if szui.on_connect then
            szui.on_connect(...)
        end
    end)
    add("sysProtocolEnabled", function(...)
        if szui.on_connect then
            szui.on_connect(...)
        end
    end)
    add("sysWindowResizeEvent", function()
        if szui.on_resize then
            szui.on_resize()
        end
    end)
    add("sysSettingChanged", function()
        if szui.on_resize then
            szui.on_resize()
        end
    end)
end

function szui.on_connect(...)
    local event = ...
    local proto = select(2, ...)
    if event == "sysProtocolEnabled" and proto ~= nil then
        local name = string.lower(tostring(proto))
        if name ~= "gmcp" and name ~= "gmcp enabled" then
            return
        end
    end
    szui.handshake()
    if type(tempTimer) == "function" then
        tempTimer(0.5, function()
            szui.handshake()
        end)
    end
    if szui.refresh then
        szui.refresh()
    end
end
