-- SzramaRom UI: Geyser layout (bottom panel, mapper stays free on the right).

local GAUGE_FRONT = "font-size: 14px; font-weight: bold; color: #fff; qproperty-alignment: AlignCenter;"

function szui.panel_height()
    if szui.visible == false then
        return 0
    end
    if szui.fighting then
        return szui.PANEL_HEIGHT_COMBAT
    end
    return szui.PANEL_HEIGHT
end

function szui.apply_layout()
    local height = szui.panel_height()
    if type(setBorderBottom) == "function" then
        setBorderBottom(height)
    end
    if szui.box and szui.box.move and szui.box.resize then
        szui.box:resize("100%", height)
        szui.box:move(0, -height)
    end
    -- Keep the status block as tall as the panel so a fighting line fits.
    if szui.status and szui.status.resize then
        local sh = height - 12
        if sh < 1 then
            sh = 1
        end
        szui.status:resize("40%", sh)
    end
end

local function paint_gauge(gauge, front, back)
    if not gauge then
        return
    end
    if gauge.front and gauge.front.setStyleSheet then
        gauge.front:setStyleSheet("background-color: " .. front .. ";")
    end
    if gauge.back and gauge.back.setStyleSheet then
        gauge.back:setStyleSheet("background-color: " .. back .. ";")
    end
    if gauge.text and gauge.text.setStyleSheet then
        gauge.text:setStyleSheet(GAUGE_FRONT)
    end
end

local function make_gauge(name, y, parent)
    return Geyser.Gauge:new({
        name = name,
        x = 8,
        y = y,
        width = "56%",
        height = 26,
    }, parent)
end

function szui.create()
    if szui.box then
        return szui.box
    end
    if type(Geyser) ~= "table" then
        return nil
    end

    szui.fighting = false
    szui.visible = true
    if type(setBorderBottom) == "function" then
        setBorderBottom(szui.PANEL_HEIGHT)
    end

    szui.box = Geyser.Container:new({
        name = "szui.box",
        x = 0,
        y = -szui.PANEL_HEIGHT,
        width = "100%",
        height = szui.PANEL_HEIGHT,
    })

    szui.bg = Geyser.Label:new({
        name = "szui.bg",
        x = 0,
        y = 0,
        width = "100%",
        height = "100%",
    }, szui.box)
    if szui.bg.setStyleSheet then
        szui.bg:setStyleSheet("background-color: #1a1a1a; border-top: 1px solid #444;")
    end
    if szui.bg.echo then
        szui.bg:echo("")
    end

    -- 8 + 26 + 6 + 26 + 6 + 26 + 12 = 110
    szui.hp = make_gauge("szui.hp", 8, szui.box)
    szui.mana = make_gauge("szui.mana", 40, szui.box)
    szui.moves = make_gauge("szui.moves", 72, szui.box)
    paint_gauge(szui.hp, "#c62828", "#4a1515")
    paint_gauge(szui.mana, "#1565c0", "#0d2f5a")
    paint_gauge(szui.moves, "#9ccc65", "#3d4c1f")

    szui.status = Geyser.Label:new({
        name = "szui.status",
        x = "59%",
        y = 6,
        width = "40%",
        height = 98,
        fgColor = "white",
        color = "black",
    }, szui.box)
    if szui.status.setStyleSheet then
        szui.status:setStyleSheet(
            "background-color: #1a1a1a; color: #eee; font-size: 14px; " ..
            "font-weight: 400; padding: 6px 8px; qproperty-alignment: 'AlignTop | AlignLeft';"
        )
    end

    -- Combat gauge sits under the three bars; the panel grows to 140px when shown.
    szui.combat = Geyser.Gauge:new({
        name = "szui.combat",
        x = 8,
        y = 108,
        width = "56%",
        height = 26,
    }, szui.box)
    paint_gauge(szui.combat, "#ef6c00", "#4a2a10")

    szui.ready = true
    szui.hide_combat()
    szui.set_gauge(szui.hp, 0, 0, "HP")
    szui.set_gauge(szui.mana, 0, 0, "Mana")
    szui.set_gauge(szui.moves, 0, 0, "Moves")
    if szui.status.echo then
        szui.status:echo("<font color='#888'>Waiting for GMCP...</font>")
    end
    return szui.box
end

function szui.set_gauge(gauge, current, maximum, label)
    if not gauge or not gauge.setValue then
        return
    end
    current = szui.num(current, 0)
    maximum = szui.num(maximum, 0)
    local denom = maximum
    if denom <= 0 then
        denom = 1
    end
    local caption
    if label == "%" then
        caption = string.format("%d%%", current)
    elseif label and label ~= "" then
        caption = string.format("%s %d/%d", label, current, maximum)
    else
        caption = string.format("%d/%d", current, maximum)
    end
    gauge:setValue(
        current,
        denom,
        string.format(
            "<center><b><span style=\"font-size: 14px;\">%s</span></b></center>",
            caption
        )
    )
end

function szui.hide_combat()
    local was = szui.fighting
    szui.fighting = false
    if szui.combat and szui.combat.hide then
        szui.combat:hide()
    end
    if was and szui.ready then
        szui.apply_layout()
    end
end

function szui.show_combat(name, percent)
    name = szui.str(name, "someone")
    percent = szui.num(percent, 0)
    if percent < 0 then
        percent = 0
    end
    if percent > 100 then
        percent = 100
    end
    szui.fighting = true
    if szui.combat and szui.combat.show then
        szui.combat:show()
    end
    szui.set_gauge(szui.combat, percent, 100, "%")
    if szui.ready then
        szui.apply_layout()
    end
end

function szui.show()
    if not szui.box then
        szui.create()
    end
    szui.visible = true
    if szui.box and szui.box.show then
        szui.box:show()
    end
    szui.apply_layout()
    if szui.refresh then
        szui.refresh()
    end
end

function szui.hide()
    szui.visible = false
    if szui.box and szui.box.hide then
        szui.box:hide()
    end
    if type(setBorderBottom) == "function" then
        setBorderBottom(0)
    end
end
