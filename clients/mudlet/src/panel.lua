-- SzramaRom UI: Geyser layout (bottom panel, mapper stays free on the right).

local function place(widget, x, y, width, height)
    if not widget then
        return
    end
    if widget.move then
        widget:move(x, y)
    end
    if widget.resize then
        widget:resize(width, height)
    end
end

local function try_set_font(widget)
    if not widget then
        return
    end
    local name = szui.font_name
    if name and widget.setFont then
        szui.call_ui(function()
            widget:setFont(name)
        end)
    end
    if widget.setFontSize and szui.font_size then
        szui.call_ui(function()
            widget:setFontSize(szui.font_size)
        end)
    end
end

function szui.panel_height()
    if szui.visible == false then
        return 0
    end
    if szui.fighting then
        return szui.PANEL_HEIGHT_COMBAT
    end
    return szui.PANEL_HEIGHT
end

function szui.gauge_style()
    return szui.font_css() ..
        " font-weight: bold; color: #fff; qproperty-alignment: AlignCenter;"
end

function szui.name_label_style()
    return "background-color: #1a1a1a; color: #eee; font-weight: bold; " ..
        szui.font_css() ..
        " padding: 0 4px 0 0; qproperty-alignment: 'AlignVCenter | AlignLeft';"
end

function szui.status_style()
    return "background-color: #1a1a1a; color: #eee; font-weight: 400; " ..
        szui.font_css() ..
        " padding: 4px 8px 4px 2px; qproperty-alignment: 'AlignTop | AlignLeft';"
end

-- Geyser/Mudlet Label setFont and setStyleSheet can clear echoed text.
-- Always re-echo captions after applying fonts or styles.
function szui.name_label_html(caption)
    return string.format(
        '<b><span style="color: #eee; font-size: %s; font-family: %s;">%s</span></b>',
        szui.font_size_css(),
        szui.font_family_css():gsub('"', "'"),
        caption
    )
end

function szui.echo_name_labels()
    local function paint(label, caption)
        if not label then
            return
        end
        if label.echo then
            label:echo(szui.name_label_html(caption))
        end
        if label.show then
            label:show()
        end
        if label.raise then
            label:raise()
        end
    end
    paint(szui.hp_label, "HP")
    paint(szui.mana_label, "Mana")
    paint(szui.moves_label, "Moves")
end

function szui.apply_fonts()
    szui.read_console_font()
    if szui.hp_label and szui.hp_label.setStyleSheet then
        szui.hp_label:setStyleSheet(szui.name_label_style())
    end
    if szui.mana_label and szui.mana_label.setStyleSheet then
        szui.mana_label:setStyleSheet(szui.name_label_style())
    end
    if szui.moves_label and szui.moves_label.setStyleSheet then
        szui.moves_label:setStyleSheet(szui.name_label_style())
    end
    if szui.status and szui.status.setStyleSheet then
        szui.status:setStyleSheet(szui.status_style())
    end
    try_set_font(szui.hp_label)
    try_set_font(szui.mana_label)
    try_set_font(szui.moves_label)
    try_set_font(szui.status)
    if szui.hp then
        if szui.hp.text and szui.hp.text.setStyleSheet then
            szui.hp.text:setStyleSheet(szui.gauge_style())
        end
        try_set_font(szui.hp.text)
        try_set_font(szui.hp)
    end
    if szui.mana then
        if szui.mana.text and szui.mana.text.setStyleSheet then
            szui.mana.text:setStyleSheet(szui.gauge_style())
        end
        try_set_font(szui.mana.text)
        try_set_font(szui.mana)
    end
    if szui.moves then
        if szui.moves.text and szui.moves.text.setStyleSheet then
            szui.moves.text:setStyleSheet(szui.gauge_style())
        end
        try_set_font(szui.moves.text)
        try_set_font(szui.moves)
    end
    if szui.combat then
        if szui.combat.text and szui.combat.text.setStyleSheet then
            szui.combat.text:setStyleSheet(szui.gauge_style())
        end
        try_set_font(szui.combat.text)
        try_set_font(szui.combat)
    end
    -- Re-echo after setFont/setStyleSheet; resize from setBorderBottom
    -- otherwise leaves the name column blank.
    szui.echo_name_labels()
end

function szui.apply_layout()
    local height = szui.panel_height()
    local gh = szui.GAUGE_HEIGHT
    local gap = szui.GAUGE_GAP
    local top = szui.PANEL_PAD_TOP
    local y1 = top
    local y2 = top + gh + gap
    local y3 = top + (2 * (gh + gap))
    local y4 = szui.COMBAT_Y

    if type(setBorderBottom) == "function" then
        setBorderBottom(height)
    end
    place(szui.box, 0, -height, "100%", height)

    place(szui.hp_label, szui.LABEL_X, y1, szui.LABEL_WIDTH, gh)
    place(szui.mana_label, szui.LABEL_X, y2, szui.LABEL_WIDTH, gh)
    place(szui.moves_label, szui.LABEL_X, y3, szui.LABEL_WIDTH, gh)
    place(szui.hp, szui.GAUGE_X, y1, szui.GAUGE_WIDTH, gh)
    place(szui.mana, szui.GAUGE_X, y2, szui.GAUGE_WIDTH, gh)
    place(szui.moves, szui.GAUGE_X, y3, szui.GAUGE_WIDTH, gh)
    place(szui.combat, szui.GAUGE_X, y4, szui.GAUGE_WIDTH, gh)

    local sh = height - 12
    if sh < 1 then
        sh = 1
    end
    place(szui.status, szui.STATUS_X, 6, szui.STATUS_WIDTH, sh)
end

function szui.on_resize()
    szui.apply_fonts()
    szui.apply_layout()
    if szui.ready and szui.refresh then
        szui.refresh()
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
        gauge.text:setStyleSheet(szui.gauge_style())
    end
    try_set_font(gauge.text)
    try_set_font(gauge)
end

local function make_gauge(name, y, parent)
    return Geyser.Gauge:new({
        name = name,
        x = szui.GAUGE_X,
        y = y,
        width = szui.GAUGE_WIDTH,
        height = szui.GAUGE_HEIGHT,
    }, parent)
end

local function make_name_label(name, y, caption, parent)
    local label = Geyser.Label:new({
        name = name,
        x = szui.LABEL_X,
        y = y,
        width = szui.LABEL_WIDTH,
        height = szui.GAUGE_HEIGHT,
        fgColor = "#eeeeee",
        color = "#1a1a1a",
    }, parent)
    label.caption = caption
    if label.setStyleSheet then
        label:setStyleSheet(szui.name_label_style())
    end
    try_set_font(label)
    if label.echo then
        label:echo(szui.name_label_html(caption))
    end
    return label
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
    szui.apply_fonts()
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

    local gh = szui.GAUGE_HEIGHT
    local gap = szui.GAUGE_GAP
    local top = szui.PANEL_PAD_TOP
    local y1 = top
    local y2 = top + gh + gap
    local y3 = top + (2 * (gh + gap))

    szui.hp_label = make_name_label("szui.hp_label", y1, "HP", szui.box)
    szui.mana_label = make_name_label("szui.mana_label", y2, "Mana", szui.box)
    szui.moves_label = make_name_label("szui.moves_label", y3, "Moves", szui.box)

    szui.hp = make_gauge("szui.hp", y1, szui.box)
    szui.mana = make_gauge("szui.mana", y2, szui.box)
    szui.moves = make_gauge("szui.moves", y3, szui.box)
    paint_gauge(szui.hp, "#c62828", "#4a1515")
    paint_gauge(szui.mana, "#1565c0", "#0d2f5a")
    paint_gauge(szui.moves, "#9ccc65", "#3d4c1f")

    szui.status = Geyser.Label:new({
        name = "szui.status",
        x = szui.STATUS_X,
        y = 6,
        width = szui.STATUS_WIDTH,
        height = szui.PANEL_HEIGHT - 12,
        fgColor = "#eeeeee",
        color = "#1a1a1a",
    }, szui.box)
    if szui.status.setStyleSheet then
        szui.status:setStyleSheet(szui.status_style())
    end
    try_set_font(szui.status)

    -- Combat gauge sits under the three bars and lines up with them.
    -- The panel grows to PANEL_HEIGHT_COMBAT when it is shown.
    szui.combat = Geyser.Gauge:new({
        name = "szui.combat",
        x = szui.GAUGE_X,
        y = szui.COMBAT_Y,
        width = szui.GAUGE_WIDTH,
        height = szui.GAUGE_HEIGHT,
    }, szui.box)
    paint_gauge(szui.combat, "#ef6c00", "#4a2a10")

    szui.ready = true
    szui.hide_combat()
    szui.apply_layout()
    szui.set_gauge(szui.hp, 0, 0)
    szui.set_gauge(szui.mana, 0, 0)
    szui.set_gauge(szui.moves, 0, 0)
    if szui.status.echo then
        szui.status:echo("<font color='#888'>Waiting for GMCP...</font>")
    end
    return szui.box
end

function szui.set_gauge(gauge, current, maximum, kind)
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
    if kind == "%" then
        caption = string.format("%d%%", current)
    else
        caption = string.format("%d/%d", current, maximum)
    end
    gauge:setValue(
        current,
        denom,
        string.format(
            "<center><b><span style=\"font-size: %s; font-family: %s;\">%s</span></b></center>",
            szui.font_size_css(),
            szui.font_family_css():gsub('"', "'"),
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
