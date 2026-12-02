-- Minimal stub harness: mock Geyser/gmcp and exercise the SzramaRom UI handlers.
-- Run from clients/mudlet: lua test/harness.lua  (or lua5.4 / a local lua).

local src_dir
do
    local info = debug.getinfo(1, "S")
    local here = info and info.source or ""
    here = here:gsub("^@", "")
    if here:find("/") then
        src_dir = here:gsub("[^/]+$", "") .. "../src/"
    else
        src_dir = "src/"
    end
end

local failures = 0
local function fail(msg)
    failures = failures + 1
    io.stderr:write("FAIL: " .. msg .. "\n")
end

local function ok(cond, msg)
    if not cond then
        fail(msg)
    else
        print("ok  " .. msg)
    end
end

local function sent_supports()
    local i
    for i = 1, #_G.sent_gmcp do
        local payload = _G.sent_gmcp[i]
        if payload == szui.SUPPORTS
           or (type(payload) == "string"
               and payload:find("Core.Supports.Set", 1, true)
               and payload:find("Room 1", 1, true)) then
            return true
        end
    end
    return false
end

-- ---- mocks --------------------------------------------------------------

gmcp = {}
_G.sent_gmcp = {}
_G.border_bottom = nil

function sendGMCP(payload)
    table.insert(_G.sent_gmcp, payload)
end

function setBorderBottom(px)
    _G.border_bottom = px
end

function getMainWindowSize()
    return 1024, 768
end

function echo(text)
    -- no-op in the harness
end

function tempTimer()
    return 1
end

_G.widget_seq = 0
_G.raise_seq = 0
_G.lower_seq = 0
_G.deleted_labels = {}
_G.killed_events = {}

function deleteLabel(name)
    table.insert(_G.deleted_labels, name)
    if Geyser and Geyser.windowList then
        Geyser.windowList[name] = nil
    end
end

_G.anon_handlers = {}
_G.anon_next_id = 0

function registerAnonymousEventHandler(event, fn)
    _G.anon_next_id = _G.anon_next_id + 1
    local id = _G.anon_next_id
    _G.anon_handlers[id] = { event = event, fn = fn, alive = true, gen = id }
    return id
end

function killAnonymousEventHandler(id)
    table.insert(_G.killed_events, id)
    if _G.anon_handlers[id] then
        _G.anon_handlers[id].alive = false
    end
end

function raise_event(event, ...)
    local n = 0
    local id, h
    for id, h in pairs(_G.anon_handlers) do
        if h.alive and h.event == event then
            h.fn(event, ...)
            n = n + 1
        end
    end
    return n
end

function live_handler_ids()
    local ids = {}
    local id, h
    for id, h in pairs(_G.anon_handlers) do
        if h.alive then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    return ids
end

local function widget(kind, spec)
    local w = {}
    _G.widget_seq = _G.widget_seq + 1
    w.kind = kind
    w.name = spec.name
    w.x = spec.x
    w.y = spec.y
    w.width = spec.width
    w.height = spec.height
    w.created_at = _G.widget_seq
    w.hidden = false
    w.last_echo = nil
    w.last_echo_color = nil
    w.last_echo_align = nil
    w.last_value = nil
    w.last_max = nil
    w.last_text = nil
    w.last_font = nil
    w.last_font_size = nil
    w.last_style = nil
    w.last_raise_seq = nil
    w.last_lower_seq = nil
    w.front = { name = (spec.name or "w") .. "_front", setStyleSheet = function() end }
    w.back = { name = (spec.name or "w") .. "_back", setStyleSheet = function() end }
    w.text = {
        name = (spec.name or "w") .. "_text",
        x = 0,
        y = 0,
        width = "100%",
        height = "100%",
        last_echo = nil,
        last_echo_color = nil,
        last_echo_align = nil,
        last_style = nil,
        last_font = nil,
        last_font_size = nil,
        setStyleSheet = function(self, css)
            self.last_style = css
        end,
        setFont = function(self, name)
            self.last_font = name
        end,
        setFontSize = function(self, size)
            self.last_font_size = size
        end,
        echo = function(self, text, color, align)
            self.last_echo = text
            self.last_echo_color = color
            self.last_echo_align = align
        end,
        move = function(self, x, y)
            self.x = x
            self.y = y
        end,
        resize = function(self, width, height)
            self.width = width
            self.height = height
        end,
    }
    function w:setStyleSheet(css)
        self.last_style = css
    end
    function w:setFont(name)
        self.last_font = name
        -- Mudlet Geyser.Label:setFont can clear previously echoed text.
        self.last_echo = nil
    end
    function w:setFontSize(size)
        self.last_font_size = size
    end
    function w:echo(text, color, align)
        self.last_echo = text
        self.last_echo_color = color
        self.last_echo_align = align
    end
    function w:setValue(cur, maxv, text)
        self.last_value = cur
        self.last_max = maxv
        self.last_text = text
    end
    function w:show()
        self.hidden = false
    end
    function w:hide()
        self.hidden = true
    end
    function w:move(x, y)
        self.x = x
        self.y = y
    end
    function w:resize(width, height)
        self.width = width
        self.height = height
    end
    function w:raise()
        _G.raise_seq = _G.raise_seq + 1
        self.last_raise_seq = _G.raise_seq
    end
    function w:lower()
        _G.lower_seq = _G.lower_seq + 1
        self.last_lower_seq = _G.lower_seq
    end
    return w
end

Geyser = { Container = {}, Gauge = {}, Label = {}, windowList = {}, windows = {} }

local function register(w)
    if w and w.name then
        Geyser.windowList[w.name] = w
    end
    return w
end

function Geyser.Container:new(spec)
    return register(widget("container", spec))
end
function Geyser.Gauge:new(spec)
    return register(widget("gauge", spec))
end
function Geyser.Label:new(spec)
    return register(widget("label", spec))
end

-- ---- load sources -------------------------------------------------------

dofile(src_dir .. "core.lua")
dofile(src_dir .. "panel.lua")
dofile(src_dir .. "handlers.lua")
dofile(src_dir .. "connect.lua")
dofile(src_dir .. "alias.lua")
dofile(src_dir .. "init.lua")

ok(szui ~= nil, "szui namespace exists")
ok(szui.VERSION == "1.0.8", "version set")

-- font helpers: getFont / getFontSize are absent here, so use the fallback
ok(szui.font_name == nil, "nil getFont uses no named family")
ok(szui.font_size == 11, "fallback font size is 11pt")
ok(szui.font_family_css():find("Menlo", 1, true) ~= nil, "fallback includes Menlo")
ok(szui.font_family_css():find("DejaVu Sans Mono", 1, true) ~= nil,
   "fallback includes DejaVu Sans Mono")
ok(szui.font_size_css() == "11pt", "fallback css is 11pt")
ok(szui.LABEL_X == 10, "labels start at 10px")
ok(szui.LABEL_WIDTH == 52, "label column is just wide enough for Moves")
ok(szui.LABEL_GAP == 8, "8px gap after the labels")
ok(szui.GAUGE_X == 70, "bars start at 70px")
ok(szui.GAUGE_WIDTH == math.floor(1024 * 0.35), "gauges are 35% of the window in px")
ok(szui.STATUS_GAP == 12, "status gap is 12px")
ok(szui.STATUS_RIGHT == 20, "status box leaves a 20px right margin")
ok(szui.STATUS_X == 70 + szui.GAUGE_WIDTH + 12, "status box starts after the bars")
ok(szui.STATUS_WIDTH == 1024 - szui.STATUS_X - 20, "status width stops 20px short of the edge")
ok(szui.PANEL_HEIGHT == szui.PANEL_PAD_TOP + (3 * szui.GAUGE_HEIGHT)
   + (2 * szui.GAUGE_GAP) + szui.PANEL_PAD_BOTTOM,
   "idle height follows the three-bar stack")
ok(szui.PANEL_HEIGHT_COMBAT == szui.PANEL_PAD_TOP + (4 * szui.GAUGE_HEIGHT)
   + (3 * szui.GAUGE_GAP) + szui.PANEL_PAD_BOTTOM,
   "combat height follows the four-bar stack")

-- helpers are nil-safe
ok(szui.num(nil) == 0, "num(nil) -> 0")
ok(szui.num("12") == 12, "num('12') -> 12")
ok(szui.num("x", 7) == 7, "num('x', 7) -> 7")
ok(szui.str(nil) == "--", "str(nil) -> --")
ok(szui.str(3) == "3", "str(3) -> '3'")
ok(szui.get(nil, "Char") == nil, "get(nil) is nil")
ok(szui.get({Char = {Vitals = {hp = 4}}}, "Char", "Vitals", "hp") == 4,
   "get() walks tables")
ok(szui.get({Char = {}}, "Char", "Vitals", "hp") == nil,
   "get() stops on missing child")
ok(szui.align_text(500) == "good (500)", "alignment good (n)")
ok(szui.align_text(-400) == "evil (-400)", "alignment evil (n)")
ok(szui.align_text(-13) == "neutral (-13)", "alignment neutral (n)")

-- init with no gmcp tables yet
gmcp = {}
szui.init()
ok(szui.ready == true, "init creates the panel")
ok(_G.border_bottom == szui.PANEL_HEIGHT, "bottom border reserved")
ok(szui.hp.last_text:find("0/0", 1, true) ~= nil, "empty vitals render 0/0")
ok(szui.hp.last_text:find("HP 0/0", 1, true) == nil, "empty vitals omit HP prefix")
ok(szui.hp_label.last_echo:find("HP", 1, true) ~= nil, "HP label sits beside the bar")
ok(szui.mana_label.last_echo:find("Mana", 1, true) ~= nil, "Mana label sits beside the bar")
ok(szui.moves_label.last_echo:find("Moves", 1, true) ~= nil, "Moves label sits beside the bar")
ok(szui.box.x == 0, "container is anchored at x=0")
ok(szui.hp.width == szui.GAUGE_WIDTH, "hp gauge width is 35% in px")
ok(szui.hp_label.x == 10, "HP label is at x=10")
ok(szui.hp_label.width == 52, "HP label is 52px wide")
ok(szui.hp.x == 70, "hp bar sits at x=70")
ok(szui.status.x == szui.STATUS_X, "status x is just after the bars")
ok(szui.status.width == szui.STATUS_WIDTH, "status width leaves a right margin")
ok(szui.status.last_style:find("16px", 1, true) ~= nil, "status stylesheet has right padding")
ok(szui.hp_label.last_style:find("font-weight: 400", 1, true) ~= nil,
   "HP/Mana/Moves labels are not bold")
ok((szui.hp_label.last_echo or ""):find("<b>", 1, true) == nil,
   "HP label html is not wrapped in <b>")
ok(szui.hp_label.last_style:find("AlignLeft", 1, true) ~= nil,
   "name labels are left-aligned")
ok(szui.hp_label.last_style:find("transparent", 1, true) ~= nil,
   "name labels have a transparent background")
ok(szui.hp_label.last_echo_align == "l", "name labels echo with left align")
ok(szui.hp.text.last_echo_align == "c", "gauge text echoes with center align")
ok(szui.hp.text.x == 0 and szui.hp.text.width == "100%",
   "gauge text fills the bar, not the parent")
ok(szui.hp_label.last_style:find("#ffffff", 1, true) ~= nil
   or szui.hp_label.last_echo:find("#ffffff", 1, true) ~= nil,
   "name labels use explicit white text")
ok(szui.bg.created_at < szui.hp_label.created_at,
   "background label is created before the name labels")
ok(szui.hp_label.last_raise_seq ~= nil
   and szui.bg.last_lower_seq ~= nil
   and szui.hp_label.last_raise_seq > 0,
   "name labels are raised over the background")
ok(szui.box.name:find("szui_108_", 1, true) ~= nil, "widgets use unique versioned names")
ok(szui.hp_label.name ~= "szui.hp_label", "name labels do not reuse old dotted names")
ok(szui.status.last_echo:find("Unknown", 1, true) ~= nil
   or szui.status.last_echo:find("Waiting", 1, true) ~= nil
   or szui.status.last_echo:find("--", 1, true) ~= nil,
   "status is safe with empty gmcp")
ok(szui.combat.hidden == true, "combat hidden when not fighting")
ok(sent_supports(), "init handshake sends Supports.Set")
ok(sent_supports(), "Supports.Set includes Room 1 for the generic mapper")
local saw_hello = false
for i = 1, #_G.sent_gmcp do
    if type(_G.sent_gmcp[i]) == "string"
       and _G.sent_gmcp[i]:find("Core.Hello", 1, true) then
        saw_hello = true
    end
end
ok(saw_hello, "init handshake also sends Core.Hello")

-- populate vitals (including a missing field)
gmcp = {
    Char = {
        Vitals = { hp = 20, maxhp = 40, mana = 8, maxmana = 10 },
    }
}
szui.update_vitals()
ok(szui.hp.last_value == 20 and szui.hp.last_max == 40, "hp 20/40")
ok(szui.hp.last_text:find("20/40", 1, true) ~= nil, "hp text 20/40")
ok(szui.hp.last_text:find("HP 20/40", 1, true) == nil, "hp bar omits HP prefix")
ok(szui.mana.last_value == 8 and szui.mana.last_max == 10, "mana 8/10")
ok(szui.mana.last_text:find("8/10", 1, true) ~= nil, "mana text 8/10")
ok(szui.moves.last_value == 0, "missing moves treated as 0")
ok(szui.moves.last_text:find("0/0", 1, true) ~= nil, "missing moves text 0/0")
ok(szui.moves.last_text:find("Moves ", 1, true) == nil, "moves bar omits Moves prefix")

-- status, not fighting (fighting = nil)
gmcp.Char.Base = {
    name = "Leakfix", class = "warrior", race = "human",
    gender = "male", level = 60,
}
gmcp.Char.Status = {
    name = "Leakfix", level = 60, class = "warrior", race = "human",
    alignment = 0, gold = 10, silver = 181, exp = 1000, tnl = 500,
    position = "standing", fighting = nil,
}
szui.update_status()
ok(szui.status.last_echo:find("Leakfix, human warrior, neutral (0)", 1, true) ~= nil,
   "status identity line")
ok(szui.status.last_echo:find("Level 60 (500 to next level)", 1, true) ~= nil,
   "status level and tnl")
ok(szui.status.last_echo:find("Holding 10 gold, 181 silver", 1, true) ~= nil,
   "status holding gold/silver")
ok(szui.status.last_echo:find("Currently standing", 1, true) ~= nil,
   "status position line")
ok(szui.status ~= nil and szui.status.echo ~= nil,
   "status is a single Geyser.Label")
ok(szui.status_line == nil, "per-line status labels are gone")
ok((szui.status.last_echo or ""):find("<br>", 1, true) ~= nil,
   "status lines are joined by plain <br>")
ok((szui.status.last_echo or ""):find("line-height", 1, true) == nil,
   "status html does not set line-height")
ok((szui.status.last_echo or ""):find("<p", 1, true) == nil,
   "status html does not use <p> spacing")
ok((szui.status.last_style or ""):find("AlignTop", 1, true) ~= nil,
   "status label is top-aligned")
ok((szui.status.last_style or ""):find("AlignVCenter", 1, true) == nil,
   "status label is not vertically centered")
ok((szui.status.last_style or ""):find("padding: 8px", 1, true) ~= nil,
   "status label has 8px top padding")
ok(szui.status.y == 0, "status label starts at the top of the panel")
ok(szui.status.height == szui.PANEL_HEIGHT,
   "status label fills the idle panel height; text stays at the top")
ok(szui.PANEL_HEIGHT == szui.PANEL_PAD_TOP + szui.bar_stack_height(false)
   + szui.PANEL_PAD_BOTTOM,
   "idle height follows the bar stack")
ok(szui.enemy_label ~= nil, "Enemy label exists")
ok(szui.enemy_label.hidden == true, "Enemy label is hidden when not fighting")
ok((szui.enemy_label.last_echo or ""):find("Enemy", 1, true) ~= nil,
   "Enemy label text is Enemy")
ok((szui.enemy_label.last_style or ""):find("font-weight: 400", 1, true) ~= nil,
   "Enemy label is plain weight")
ok(szui.combat.hidden == true, "combat still hidden when fighting is nil")
ok(_G.border_bottom == szui.PANEL_HEIGHT, "idle panel stays compact")

-- fighting toggle on
gmcp.Char.Status.fighting = { name = "a goblin", hp = 75 }
gmcp.Char.Status.position = "fighting"
szui.update_status()
ok(szui.combat.hidden == false, "combat shown when fighting")
ok(szui.combat.last_value == 75 and szui.combat.last_max == 100,
   "combat gauge is health percent")
ok(szui.combat.last_text:find("75%", 1, true) ~= nil, "combat gauge text is percent")
ok(szui.status.last_echo:find("Currently fighting", 1, true) ~= nil,
   "position fighting")
ok(szui.status.last_echo:find("Fighting a goblin (75%)", 1, true) ~= nil,
   "fighting line names opponent and percent")
ok((szui.status.last_echo or ""):find("Currently fighting<br>Fighting a goblin (75%)", 1, true) ~= nil
   or (szui.status.last_echo or ""):find("Currently fighting<br />Fighting a goblin (75%)", 1, true) ~= nil,
   "fighting line is one more <br> line in the same label")
ok(szui.enemy_label.hidden == false, "Enemy label is shown with the combat gauge")
ok(szui.enemy_label.y == szui.COMBAT_Y, "Enemy label sits beside the opponent gauge")
ok(_G.border_bottom == szui.PANEL_HEIGHT_COMBAT, "panel grows for the combat gauge")
ok(szui.PANEL_HEIGHT_COMBAT == szui.PANEL_PAD_TOP + szui.bar_stack_height(true)
   + szui.PANEL_PAD_BOTTOM,
   "combat height follows the four-bar stack")
ok(szui.status.y == 0, "status label stays at the top while fighting")
ok(szui.status.height == szui.PANEL_HEIGHT_COMBAT,
   "status label fills the combat panel height; text stays at the top")

-- fighting toggle off
gmcp.Char.Status.fighting = nil
gmcp.Char.Status.position = "standing"
szui.update_status()
ok(szui.combat.hidden == true, "combat hidden again when fight ends")
ok(szui.enemy_label.hidden == true, "Enemy label hides when the fight ends")
ok(_G.border_bottom == szui.PANEL_HEIGHT, "panel shrinks when the fight ends")

-- Base-only update (Status missing some fields)
gmcp.Char.Status = {}
szui.update_base()
ok(szui.status.last_echo:find("Leakfix, human warrior, neutral (0)", 1, true) ~= nil,
   "base name used when status is empty")
ok(szui.status.last_echo:find("Level 60", 1, true) ~= nil,
   "base level used when status is empty")
ok(szui.status.last_echo:find("to next level", 1, true) == nil,
   "tnl omitted when not present")

-- handshake + connect event
_G.sent_gmcp = {}
szui.on_connect("sysConnectionEvent")
ok(sent_supports(), "sysConnectionEvent sends Supports.Set")

_G.sent_gmcp = {}
szui.on_connect("sysProtocolEnabled", "MSDP")
ok(#_G.sent_gmcp == 0, "non-GMCP protocol is ignored")
szui.on_connect("sysProtocolEnabled", "GMCP")
ok(sent_supports(), "sysProtocolEnabled GMCP sends Supports.Set")

-- show / hide
szui.hide()
ok(_G.border_bottom == 0, "hide clears the bottom border")
ok(szui.box.hidden == true, "hide hides the container")
szui.show()
ok(_G.border_bottom == szui.PANEL_HEIGHT, "show restores the border")
ok(szui.box.hidden == false, "show shows the container")

szui.on_alias("hide")
ok(szui.visible == false, "alias hide")
szui.on_alias("show")
ok(szui.visible == true, "alias show")

-- Teardown: leftover Geyser objects and stored event handler IDs
local old_box_name = szui.box.name
local leftover = { name = "szui.old_hp", hidden = false }
function leftover:hide()
    self.hidden = true
end
Geyser.windowList["szui.old_hp"] = leftover
szui.event_ids[#szui.event_ids + 1] = 99
_G.deleted_labels = {}
_G.killed_events = {}
szui.destroy()
ok(szui.box == nil, "destroy clears the container")
ok(leftover.hidden == true, "destroy hides leftover Geyser windows")
local deleted_old = false
for i = 1, #_G.deleted_labels do
    if _G.deleted_labels[i] == "szui.old_hp" or _G.deleted_labels[i] == old_box_name then
        deleted_old = true
    end
end
ok(deleted_old, "destroy deletes leftover and current labels")
ok(Geyser.windowList["szui.old_hp"] == nil, "destroy unregisters leftover windowList entries")
local saw99 = false
for i = 1, #_G.killed_events do
    if _G.killed_events[i] == 99 then
        saw99 = true
    end
end
ok(saw99, "destroy kills stored anonymous event handlers")
ok(#szui.event_ids == 0, "destroy clears stored event ids")
ok(_G.border_bottom == 0, "destroy resets the bottom border")

szui.create()
ok(szui.box ~= nil, "create works after destroy")
ok(szui.box.name ~= old_box_name, "rebuild uses a new unique name")
ok(szui.hp_label.last_echo:find("HP", 1, true) ~= nil,
   "labels are echoed on a fresh create")

szui.on_alias("reset")
ok(szui.box ~= nil, "alias reset rebuilds the panel")
ok(szui.hp_label.last_echo:find("HP", 1, true) ~= nil,
   "reset leaves HP visible")
ok(szui.mana_label.last_echo:find("Mana", 1, true) ~= nil,
   "reset leaves Mana visible")
ok(szui.moves_label.last_echo:find("Moves", 1, true) ~= nil,
   "reset leaves Moves visible")
ok(szui.hp.x == 70, "reset keeps bars at x=70")

-- Event handlers must survive install -> reset across two generations
local ids_after_reset = live_handler_ids()
ok(#ids_after_reset > 0, "reset registers a new handler generation")
ok(raise_event("gmcp.Char.Vitals") >= 1, "gmcp.Char.Vitals still fires after reset")
ok(raise_event("gmcp.Char.Status") >= 1, "gmcp.Char.Status still fires after reset")

gmcp.Char.Vitals = { hp = 7, maxhp = 10, mana = 2, maxmana = 5, moves = 3, maxmoves = 9 }
local fired = raise_event("gmcp.Char.Vitals")
ok(fired == 1, "only one generation handles Char.Vitals")
ok(szui.hp.last_value == 7 and szui.hp.last_max == 10,
   "handler updates the panel after reset")

local gen1 = {}
for i = 1, #ids_after_reset do
    gen1[i] = ids_after_reset[i]
end
szui.reset()
local gen2 = live_handler_ids()
ok(#gen2 > 0, "second reset registers handlers")
local overlap = false
local i, j
for i = 1, #gen1 do
    for j = 1, #gen2 do
        if gen1[i] == gen2[j] then
            overlap = true
        end
    end
end
ok(overlap == false, "second generation uses new handler IDs")
ok(raise_event("gmcp.Char.Vitals") == 1, "only the latest generation fires")
gmcp.Char.Vitals = { hp = 8, maxhp = 10, mana = 2, maxmana = 5, moves = 3, maxmoves = 9 }
raise_event("gmcp.Char.Vitals")
ok(szui.hp.last_value == 8, "second generation still updates the panel")
gmcp.Char.Status = {
    name = "Leakfix", level = 60, class = "warrior", race = "human",
    alignment = 0, gold = 10, silver = 20, exp = 1000, tnl = 1374,
    position = "standing", fighting = { name = "a goblin", hp = 40 },
}
raise_event("gmcp.Char.Status")
ok(szui.status.last_echo:find("Fighting a goblin (40%)", 1, true) ~= nil,
   "Status handler shows the fighting line after reset")
ok(szui.combat.hidden == false, "Status handler shows the combat gauge")

-- Console font: getFont / getFontSize("main"), including a nil fallback
function getFont(win)
    if _G.fake_font == false then
        return nil
    end
    return _G.fake_font
end
function getFontSize(win)
    if _G.fake_font_size == false then
        return nil
    end
    return _G.fake_font_size
end

_G.fake_font = "Bitstream Vera Sans Mono"
_G.fake_font_size = 14
if gmcp.Char and gmcp.Char.Status then
    gmcp.Char.Status.fighting = nil
    gmcp.Char.Status.position = "standing"
end
szui.fighting = false
if szui.update_status then
    szui.update_status()
end
szui.on_resize()
ok(szui.font_name == "Bitstream Vera Sans Mono", "uses main console font")
ok(szui.font_size == 14, "uses the console font size as-is")
ok(szui.font_family_css():find("Bitstream Vera Sans Mono", 1, true) ~= nil,
   "css leads with the console font")
ok(szui.font_family_css():find("Menlo", 1, true) ~= nil,
   "css still lists the fallback stack")
ok(szui.status.last_style:find("14pt", 1, true) ~= nil, "status stylesheet is 14pt")
ok(szui.hp_label.last_style:find("14pt", 1, true) ~= nil, "name labels are 14pt")
ok(szui.hp_label.last_font == "Bitstream Vera Sans Mono", "setFont on the HP label")
ok(szui.hp_label.last_font_size == 14, "setFontSize on the HP label")
ok(szui.hp.text.last_style:find("14pt", 1, true) ~= nil, "gauge text stylesheet is 14pt")
ok(szui.hp.text.last_echo_align == "c", "gauge numbers stay center-aligned after resize")
ok((szui.status.last_echo or ""):find("14pt", 1, true) ~= nil
   or (szui.status.last_style or ""):find("14pt", 1, true) ~= nil,
   "status html or stylesheet is 14pt")
ok(szui.GAUGE_HEIGHT == 28, "gauge height follows the font")
ok(_G.border_bottom == szui.PANEL_HEIGHT, "border follows the new idle height")
ok(szui.hp_label.last_echo:find("HP", 1, true) ~= nil,
   "HP label is re-echoed after font application")
ok(szui.mana_label.last_echo:find("Mana", 1, true) ~= nil,
   "Mana label is re-echoed after font application")
ok(szui.moves_label.last_echo:find("Moves", 1, true) ~= nil,
   "Moves label is re-echoed after font application")

-- apply_fonts alone must restore captions even if setFont cleared them
szui.hp_label.last_echo = nil
szui.mana_label.last_echo = nil
szui.moves_label.last_echo = nil
local status_before = szui.status.last_echo
szui.status.last_echo = nil
szui.apply_fonts()
ok(szui.hp_label.last_echo:find("HP", 1, true) ~= nil,
   "apply_fonts restores HP after setFont wipe")
ok(szui.mana_label.last_echo:find("Mana", 1, true) ~= nil,
   "apply_fonts restores Mana after setFont wipe")
ok(szui.moves_label.last_echo:find("Moves", 1, true) ~= nil,
   "apply_fonts restores Moves after setFont wipe")
ok(szui.status.last_echo ~= nil and szui.status.last_echo == status_before,
   "apply_fonts re-echoes status text after setFont wipe")

-- nil from getFont / getFontSize falls back again
_G.fake_font = false
_G.fake_font_size = false
szui.read_console_font()
ok(szui.font_name == nil, "nil getFont falls back to no named family")
ok(szui.font_size == 11, "nil getFontSize falls back to 11pt")
ok(szui.font_family_css():find("Menlo", 1, true) ~= nil,
   "nil getFont uses the monospace stack")

-- out-of-range sizes are clamped
_G.fake_font = "Menlo"
_G.fake_font_size = 4
szui.read_console_font()
ok(szui.font_size == 11, "tiny main font is clamped to 11pt")
_G.fake_font_size = 40
szui.read_console_font()
ok(szui.font_size == 16, "huge main font is clamped to 16pt")

if failures > 0 then
    io.stderr:write(string.format("%d assertion(s) failed\n", failures))
    os.exit(1)
end
print("All harness checks passed.")
