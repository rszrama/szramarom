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
    -- No padding/margin: leftover padding-left would shove the numbers right.
    return szui.font_css() ..
        " font-weight: bold; color: #ffffff; padding: 0; margin: 0; " ..
        "padding-left: 0; qproperty-alignment: AlignCenter;"
end

function szui.name_label_style()
    return "background-color: transparent; background: none; color: #ffffff; " ..
        "font-weight: 400; " .. szui.font_css() ..
        " padding: 0; margin: 0; qproperty-alignment: 'AlignVCenter | AlignLeft';"
end

function szui.status_style()
    return "background-color: #1a1a1a; color: #eee; font-weight: 400; " ..
        szui.font_css() ..
        " padding: 4px 16px 4px 2px; qproperty-alignment: 'AlignVCenter | AlignLeft';"
end

-- Geyser/Mudlet Label setFont and setStyleSheet can clear echoed text.
-- Always re-echo captions after applying fonts or styles.
function szui.name_label_html(caption)
    return string.format(
        '<span style="color: #ffffff; font-size: %s; font-family: %s;">%s</span>',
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
            -- color + left alignment; extra args are ignored on older Mudlet
            label:echo(szui.name_label_html(caption), "white", "l")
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
    -- Enemy is shown only with the combat gauge.
    if szui.enemy_label then
        if szui.enemy_label.echo then
            szui.enemy_label:echo(szui.name_label_html("Enemy"), "white", "l")
        end
        if szui.fighting then
            if szui.enemy_label.show then
                szui.enemy_label:show()
            end
        elseif szui.enemy_label.hide then
            szui.enemy_label:hide()
        end
        if szui.enemy_label.raise then
            szui.enemy_label:raise()
        end
    end
end

-- Keep the full-width background behind the gauges and name labels.
function szui.raise_foreground()
    if szui.bg and szui.bg.lower then
        szui.bg:lower()
    end
    local function up(widget)
        if widget and widget.raise then
            widget:raise()
        end
    end
    up(szui.hp)
    up(szui.mana)
    up(szui.moves)
    up(szui.combat)
    local i
    if type(szui.status_line) == "table" then
        for i = 1, 5 do
            up(szui.status_line[i])
        end
    end
    -- Name labels last so a 100% background label cannot cover them.
    szui.echo_name_labels()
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
    if szui.enemy_label and szui.enemy_label.setStyleSheet then
        szui.enemy_label:setStyleSheet(szui.name_label_style())
    end
    if type(szui.status_line) == "table" then
        local i
        for i = 1, 5 do
            local line = szui.status_line[i]
            if line and line.setStyleSheet then
                line:setStyleSheet(szui.status_style())
            end
            try_set_font(line)
        end
    end
    try_set_font(szui.hp_label)
    try_set_font(szui.mana_label)
    try_set_font(szui.moves_label)
    try_set_font(szui.enemy_label)
    local function style_gauge(gauge)
        if not gauge then
            return
        end
        if gauge.text and gauge.text.setStyleSheet then
            gauge.text:setStyleSheet(szui.gauge_style())
        end
        try_set_font(gauge.text)
        -- Do not setFont on the Gauge container itself; it can shift the
        -- inner text label.
    end
    style_gauge(szui.hp)
    style_gauge(szui.mana)
    style_gauge(szui.moves)
    style_gauge(szui.combat)
    szui.echo_name_labels()
end

function szui.place_gauge_text(gauge)
    -- The caption label must fill the bar, not the parent container.
    -- A leftover/full-width text widget makes "centered" numbers sit
    -- halfway across the visible bar.
    if not gauge or not gauge.text then
        return
    end
    if gauge.text.move then
        gauge.text:move(0, 0)
    end
    if gauge.text.resize then
        gauge.text:resize("100%", "100%")
    end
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
    -- Container is always anchored at the left edge of the main window.
    place(szui.box, 0, -height, "100%", height)
    if szui.bg then
        place(szui.bg, 0, 0, "100%", "100%")
    end

    place(szui.hp_label, szui.LABEL_X, y1, szui.LABEL_WIDTH, gh)
    place(szui.mana_label, szui.LABEL_X, y2, szui.LABEL_WIDTH, gh)
    place(szui.moves_label, szui.LABEL_X, y3, szui.LABEL_WIDTH, gh)
    place(szui.enemy_label, szui.LABEL_X, y4, szui.LABEL_WIDTH, gh)
    place(szui.hp, szui.GAUGE_X, y1, szui.GAUGE_WIDTH, gh)
    place(szui.mana, szui.GAUGE_X, y2, szui.GAUGE_WIDTH, gh)
    place(szui.moves, szui.GAUGE_X, y3, szui.GAUGE_WIDTH, gh)
    place(szui.combat, szui.GAUGE_X, y4, szui.GAUGE_WIDTH, gh)
    szui.place_gauge_text(szui.hp)
    szui.place_gauge_text(szui.mana)
    szui.place_gauge_text(szui.moves)
    szui.place_gauge_text(szui.combat)

    local i
    if type(szui.status_line) == "table" then
        for i = 1, 5 do
            place(
                szui.status_line[i],
                szui.STATUS_X,
                szui.status_line_y(i),
                szui.STATUS_WIDTH,
                szui.STATUS_LINE_HEIGHT
            )
        end
    end
    szui.raise_foreground()
end

function szui.on_resize()
    if not szui.box then
        return
    end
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
    szui.place_gauge_text(gauge)
end

local function make_gauge(part, y, parent)
    local gauge = Geyser.Gauge:new({
        name = szui.widget_name(part),
        x = szui.GAUGE_X,
        y = y,
        width = szui.GAUGE_WIDTH,
        height = szui.GAUGE_HEIGHT,
    }, parent)
    szui.place_gauge_text(gauge)
    return gauge
end

local function make_name_label(part, y, caption, parent)
    local label = Geyser.Label:new({
        name = szui.widget_name(part),
        x = szui.LABEL_X,
        y = y,
        width = szui.LABEL_WIDTH,
        height = szui.GAUGE_HEIGHT,
        fgColor = "white",
    }, parent)
    label.caption = caption
    if label.setStyleSheet then
        label:setStyleSheet(szui.name_label_style())
    end
    try_set_font(label)
    if label.echo then
        label:echo(szui.name_label_html(caption), "white", "l")
    end
    return label
end


local function make_status_line(index, parent)
    local label = Geyser.Label:new({
        name = szui.widget_name("status_" .. tostring(index)),
        x = szui.STATUS_X,
        y = szui.status_line_y(index),
        width = szui.STATUS_WIDTH,
        height = szui.STATUS_LINE_HEIGHT,
        fgColor = "#eeeeee",
    }, parent)
    if label.setStyleSheet then
        label:setStyleSheet(szui.status_style())
    end
    try_set_font(label)
    return label
end

function szui.set_status_lines(lines)
    lines = lines or {}
    if type(szui.status_line) ~= "table" then
        return
    end
    local texts = {}
    local i
    for i = 1, 5 do
        local label = szui.status_line[i]
        local text = lines[i]
        if type(text) == "string" and text ~= "" then
            texts[#texts + 1] = text
            if label then
                if label.setStyleSheet then
                    label:setStyleSheet(szui.status_style())
                end
                try_set_font(label)
                if label.echo then
                    label:echo(string.format(
                        '<span style="color: #eee; font-size: %s; font-family: %s;">%s</span>',
                        szui.font_size_css(),
                        szui.font_family_css():gsub('"', "'"),
                        text
                    ), "white", "l")
                end
                if label.show then
                    label:show()
                end
            end
        elseif label then
            if label.echo then
                label:echo("")
            end
            if label.hide then
                label:hide()
            end
        end
    end
    -- Record used by the harness and by apply_fonts refresh checks.
    szui.status = szui.status or {}
    szui.status.last_echo = table.concat(texts, "\n")
    szui.status.last_style = szui.status_style()
    szui.status.x = szui.STATUS_X
    szui.status.width = szui.STATUS_WIDTH
    szui.status.y = szui.status_line_y(1)
end

-- Hide and delete any leftover SzramaRom UI from a previous install/session.
function szui.kill_event_handlers()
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

function szui.destroy()
    szui.ready = false
    szui.kill_event_handlers()

    local names = {}
    local function remember(widget)
        if type(widget) ~= "table" then
            return
        end
        if widget.hide then
            pcall(function()
                widget:hide()
            end)
        end
        if type(widget.name) == "string" then
            names[#names + 1] = widget.name
        end
        remember(widget.front)
        remember(widget.back)
        remember(widget.text)
    end

    remember(szui.hp_label)
    remember(szui.mana_label)
    remember(szui.moves_label)
    remember(szui.enemy_label)
    remember(szui.hp)
    remember(szui.mana)
    remember(szui.moves)
    remember(szui.combat)
    if type(szui.status_line) == "table" then
        local i
        for i = 1, 5 do
            remember(szui.status_line[i])
        end
    end
    remember(szui.bg)
    remember(szui.box)

    local function sweep(list)
        if type(list) ~= "table" then
            return
        end
        local name, win
        for name, win in pairs(list) do
            if type(name) == "string" and name:find("^szui") then
                names[#names + 1] = name
                if type(win) == "table" and win.hide then
                    pcall(function()
                        win:hide()
                    end)
                end
            end
        end
    end
    if type(Geyser) == "table" then
        sweep(Geyser.windowList)
        sweep(Geyser.windows)
        if type(Geyser.Container) == "table" then
            sweep(Geyser.Container.windowList)
        end
    end

    local seen = {}
    local i
    for i = 1, #names do
        local name = names[i]
        if not seen[name] then
            seen[name] = true
            if type(deleteLabel) == "function" then
                pcall(deleteLabel, name)
            end
            if type(Geyser) == "table" and type(Geyser.windowList) == "table" then
                Geyser.windowList[name] = nil
            end
            if type(Geyser) == "table" and type(Geyser.windows) == "table" then
                Geyser.windows[name] = nil
            end
        end
    end

    szui.hp_label = nil
    szui.mana_label = nil
    szui.moves_label = nil
    szui.enemy_label = nil
    szui.hp = nil
    szui.mana = nil
    szui.moves = nil
    szui.combat = nil
    szui.status_line = nil
    szui.status = nil
    szui.bg = nil
    szui.box = nil
    szui.fighting = false
    if type(setBorderBottom) == "function" then
        setBorderBottom(0)
    end
end

function szui.create()
    if type(Geyser) ~= "table" then
        return nil
    end
    if szui.box then
        return szui.box
    end

    szui.generation = (szui.generation or 0) + 1
    szui.fighting = false
    szui.visible = true
    szui.read_console_font()
    if type(setBorderBottom) == "function" then
        setBorderBottom(szui.PANEL_HEIGHT)
    end

    szui.box = Geyser.Container:new({
        name = szui.widget_name("box"),
        x = 0,
        y = -szui.PANEL_HEIGHT,
        width = "100%",
        height = szui.PANEL_HEIGHT,
    })
    if szui.box.setStyleSheet then
        szui.box:setStyleSheet(
            "background-color: #1a1a1a; border-top: 1px solid #444;"
        )
    end

    -- Background first (behind everything). It is lowered again after layout
    -- because a container resize can restack a 100% child on top.
    szui.bg = Geyser.Label:new({
        name = szui.widget_name("bg"),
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
    if szui.bg.lower then
        szui.bg:lower()
    end

    local gh = szui.GAUGE_HEIGHT
    local gap = szui.GAUGE_GAP
    local top = szui.PANEL_PAD_TOP
    local y1 = top
    local y2 = top + gh + gap
    local y3 = top + (2 * (gh + gap))

    szui.hp_label = make_name_label("hp_label", y1, "HP", szui.box)
    szui.mana_label = make_name_label("mana_label", y2, "Mana", szui.box)
    szui.moves_label = make_name_label("moves_label", y3, "Moves", szui.box)

    szui.hp = make_gauge("hp", y1, szui.box)
    szui.mana = make_gauge("mana", y2, szui.box)
    szui.moves = make_gauge("moves", y3, szui.box)
    paint_gauge(szui.hp, "#c62828", "#4a1515")
    paint_gauge(szui.mana, "#1565c0", "#0d2f5a")
    paint_gauge(szui.moves, "#9ccc65", "#3d4c1f")

    szui.status_line = {}
    do
        local i
        for i = 1, 5 do
            szui.status_line[i] = make_status_line(i, szui.box)
        end
    end
    szui.set_status_lines({"Waiting for GMCP..."})

    szui.combat = Geyser.Gauge:new({
        name = szui.widget_name("combat"),
        x = szui.GAUGE_X,
        y = szui.COMBAT_Y,
        width = szui.GAUGE_WIDTH,
        height = szui.GAUGE_HEIGHT,
    }, szui.box)
    paint_gauge(szui.combat, "#ef6c00", "#4a2a10")
    szui.enemy_label = make_name_label(
        "enemy_label", szui.COMBAT_Y, "Enemy", szui.box)

    szui.ready = true
    szui.hide_combat()
    szui.apply_fonts()
    szui.apply_layout()
    szui.set_gauge(szui.hp, 0, 0)
    szui.set_gauge(szui.mana, 0, 0)
    szui.set_gauge(szui.moves, 0, 0)
    szui.register_handlers()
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
    -- Plain caption (no <center> wrapper). Centering comes from the
    -- text widget being 100% of the bar plus echo(..., nil, "c").
    gauge:setValue(current, denom, caption)
    szui.place_gauge_text(gauge)
    if gauge.text then
        if gauge.text.setStyleSheet then
            gauge.text:setStyleSheet(szui.gauge_style())
        end
        if gauge.text.echo then
            gauge.text:echo(caption, "white", "c")
        end
    end
end

function szui.hide_combat()
    local was = szui.fighting
    szui.fighting = false
    if szui.combat and szui.combat.hide then
        szui.combat:hide()
    end
    if szui.enemy_label and szui.enemy_label.hide then
        szui.enemy_label:hide()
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
    if szui.enemy_label and szui.enemy_label.show then
        szui.enemy_label:show()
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

function szui.reset()
    szui.destroy()
    szui.create()
    if szui.refresh then
        szui.refresh()
    end
    szui.handshake()
end
