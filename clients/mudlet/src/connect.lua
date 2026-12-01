-- SzramaRom UI: GMCP handshake.
--
-- "Char 1" enables Char.Vitals/Status/Base (server parent-prefix match).
-- "Room 1" enables Room.Info so Mudlet's Generic Mapper keeps working.
-- Core.Supports.Set replaces the per-connection list, so Room is included
-- on purpose; do not drop it if you edit this string.

function szui.handshake()
    if type(sendGMCP) == "function" then
        sendGMCP(szui.SUPPORTS)
    end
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
