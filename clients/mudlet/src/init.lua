-- SzramaRom UI: create the panel and paint any GMCP data already present.

function szui.init()
    szui.create()
    szui.apply_layout()
    szui.refresh()
    -- If the package is installed mid-session, advertise supports immediately.
    if type(sendGMCP) == "function" then
        szui.handshake()
    end
end
