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

local function widget(kind, spec)
    local w = {}
    w.kind = kind
    w.name = spec.name
    w.x = spec.x
    w.y = spec.y
    w.width = spec.width
    w.height = spec.height
    w.hidden = false
    w.last_echo = nil
    w.last_value = nil
    w.last_max = nil
    w.last_text = nil
    w.last_font = nil
    w.last_font_size = nil
    w.last_style = nil
    w.front = { setStyleSheet = function() end }
    w.back = { setStyleSheet = function() end }
    w.text = {
        setStyleSheet = function(self, css)
            self.last_style = css
        end,
        setFont = function(self, name)
            self.last_font = name
        end,
        setFontSize = function(self, size)
            self.last_font_size = size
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
    function w:echo(text)
        self.last_echo = text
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
    return w
end

Geyser = { Container = {}, Gauge = {}, Label = {} }

function Geyser.Container:new(spec)
    return widget("container", spec)
end
function Geyser.Gauge:new(spec)
    return widget("gauge", spec)
end
function Geyser.Label:new(spec)
    return widget("label", spec)
end

-- ---- load sources -------------------------------------------------------

dofile(src_dir .. "core.lua")
dofile(src_dir .. "panel.lua")
dofile(src_dir .. "handlers.lua")
dofile(src_dir .. "connect.lua")
dofile(src_dir .. "alias.lua")
dofile(src_dir .. "init.lua")

ok(szui ~= nil, "szui namespace exists")
ok(szui.VERSION == "1.0.3", "version set")

-- font helpers: getFont / getFontSize are absent here, so use the fallback
ok(szui.font_name == nil, "nil getFont uses no named family")
ok(szui.font_size == 11, "fallback font size is 11pt")
ok(szui.font_family_css():find("Menlo", 1, true) ~= nil, "fallback includes Menlo")
ok(szui.font_family_css():find("DejaVu Sans Mono", 1, true) ~= nil,
   "fallback includes DejaVu Sans Mono")
ok(szui.font_size_css() == "11pt", "fallback css is 11pt")
ok(szui.GAUGE_WIDTH == "33%", "gauges are 33% wide")
ok(szui.LABEL_X == 6, "labels start at 6px")
ok(type(szui.LABEL_WIDTH) == "number" and szui.LABEL_WIDTH >= 52
   and szui.LABEL_WIDTH <= 80, "label width is a tight pixel column")
ok(szui.GAUGE_X == szui.LABEL_X + szui.LABEL_WIDTH + szui.LABEL_GAP,
   "bars start just after the label column")
ok(szui.STATUS_X:find("33%", 1, true) ~= nil, "status box starts after the bars")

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
ok(szui.hp.width == "33%", "hp gauge width is 33%")
ok(szui.hp_label.x == 6, "HP label is at x=6")
ok(szui.hp_label.width == szui.LABEL_WIDTH, "HP label uses the tight pixel width")
ok(szui.hp.x == szui.GAUGE_X, "hp bar sits just after the labels")
ok(tostring(szui.status.x):find("33%", 1, true) ~= nil,
   "status x is just after the bars")
ok(szui.hp_label.last_style:find("AlignLeft", 1, true) ~= nil,
   "name labels are left-aligned")
ok(szui.status.last_echo:find("Unknown", 1, true) ~= nil
   or szui.status.last_echo:find("Waiting", 1, true) ~= nil
   or szui.status.last_echo:find("--", 1, true) ~= nil,
   "status is safe with empty gmcp")
ok(szui.combat.hidden == true, "combat hidden when not fighting")
ok(_G.sent_gmcp[1] == szui.SUPPORTS, "init handshake sends Supports.Set")
ok(_G.sent_gmcp[1]:find("Room 1", 1, true) ~= nil,
   "Supports.Set includes Room 1 for the generic mapper")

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
ok(_G.border_bottom == szui.PANEL_HEIGHT_COMBAT, "panel grows for the combat gauge")

-- fighting toggle off
gmcp.Char.Status.fighting = nil
gmcp.Char.Status.position = "standing"
szui.update_status()
ok(szui.combat.hidden == true, "combat hidden again when fight ends")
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
ok(_G.sent_gmcp[1] == szui.SUPPORTS, "sysConnectionEvent sends Supports.Set")

_G.sent_gmcp = {}
szui.on_connect("sysProtocolEnabled", "MSDP")
ok(#_G.sent_gmcp == 0, "non-GMCP protocol is ignored")
szui.on_connect("sysProtocolEnabled", "GMCP")
ok(_G.sent_gmcp[1] == szui.SUPPORTS, "sysProtocolEnabled GMCP sends Supports.Set")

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
ok(szui.hp.last_text:find("14pt", 1, true) ~= nil, "gauge html is 14pt")
ok(szui.status.last_echo:find("14pt", 1, true) ~= nil, "status html is 14pt")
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
szui.apply_fonts()
ok(szui.hp_label.last_echo:find("HP", 1, true) ~= nil,
   "apply_fonts restores HP after setFont wipe")
ok(szui.mana_label.last_echo:find("Mana", 1, true) ~= nil,
   "apply_fonts restores Mana after setFont wipe")
ok(szui.moves_label.last_echo:find("Moves", 1, true) ~= nil,
   "apply_fonts restores Moves after setFont wipe")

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
