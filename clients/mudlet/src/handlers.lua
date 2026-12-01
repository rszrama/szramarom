-- SzramaRom UI: apply gmcp.Char.* tables to the panel.

function szui.update_vitals()
    if not szui.ready then
        return
    end
    local v = szui.char_table("Vitals")
    szui.set_gauge(szui.hp, v.hp, v.maxhp)
    szui.set_gauge(szui.mana, v.mana, v.maxmana)
    szui.set_gauge(szui.moves, v.moves, v.maxmoves)
end

function szui.update_status()
    if not szui.ready then
        return
    end
    local s = szui.char_table("Status")
    local b = szui.char_table("Base")
    local name = szui.str(s.name, szui.str(b.name, "Unknown"))
    local level = szui.num(s.level, szui.num(b.level, 0))
    local class = szui.str(s.class, szui.str(b.class, "--"))
    local race = szui.str(s.race, szui.str(b.race, "--"))
    local align = s.alignment
    if align == nil then
        align = b.alignment
    end
    local gold = szui.num(s.gold, 0)
    local silver = szui.num(s.silver, 0)
    local tnl = s.tnl
    local tnl_text
    if tnl == nil then
        tnl_text = "--"
    else
        tnl_text = tostring(szui.num(tnl, 0))
    end
    local position = szui.str(s.position, "--")

    local html = string.format(
        "<font color='#eee'><b>%s</b><br>" ..
        "Level %d %s %s<br>" ..
        "Alignment %s<br>" ..
        "Gold %d  Silver %d<br>" ..
        "TNL %s  %s</font>",
        name, level, race, class, szui.align_text(align),
        gold, silver, tnl_text, position
    )
    if szui.status and szui.status.echo then
        szui.status:echo(html)
    end

    local fighting = s.fighting
    if type(fighting) == "table" then
        szui.show_combat(fighting.name, fighting.hp)
    else
        szui.hide_combat()
    end
end

function szui.update_base()
    -- Base fills in name/class/race/level if Status has not arrived yet.
    szui.update_status()
end

function szui.refresh()
    szui.update_vitals()
    szui.update_status()
end
