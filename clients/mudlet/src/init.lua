-- SzramaRom UI: create the panel and paint any GMCP data already present.

function szui.init()
    -- Tear down leftovers from a previous install in this session first.
    if szui.destroy then
        szui.destroy()
    end
    szui.create()
    szui.apply_layout()
    szui.refresh()
    -- If the package is installed mid-session, advertise supports immediately.
    if type(sendGMCP) == "function" then
        szui.handshake()
    end
end
