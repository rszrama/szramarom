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

function szui.status_identity(s, b)
    local name = szui.str(s.name, szui.str(b.name, "Unknown"))
    local class = szui.str(s.class, szui.str(b.class, "--"))
    local race = szui.str(s.race, szui.str(b.race, "--"))
    local align = s.alignment
    if align == nil then
        align = b.alignment
    end
    local ident = name
    local detail = {}
    if race ~= "--" then
        table.insert(detail, race)
    end
    if class ~= "--" then
        table.insert(detail, class)
    end
    if #detail > 0 then
        ident = ident .. ", " .. table.concat(detail, " ")
    end
    ident = ident .. ", " .. szui.align_text(align)
    return ident
end

function szui.update_status()
    if not szui.ready then
        return
    end
    local s = szui.char_table("Status")
    local b = szui.char_table("Base")
    local ident = szui.status_identity(s, b)
    local level = szui.num(s.level, szui.num(b.level, 0))
    local gold = szui.num(s.gold, 0)
    local silver = szui.num(s.silver, 0)
    local position = szui.str(s.position, "--")
    local level_line
    if s.tnl == nil and b.tnl == nil then
        level_line = string.format("Level %d", level)
    else
        local tnl = s.tnl
        if tnl == nil then
            tnl = b.tnl
        end
        level_line = string.format("Level %d (%d to next level)", level, szui.num(tnl, 0))
    end

    local lines = {
        ident,
        level_line,
        string.format("Holding %d gold, %d silver", gold, silver),
        "Currently " .. position,
    }

    local fighting = s.fighting
    if type(fighting) == "table" then
        local opp = szui.str(fighting.name, "someone")
        local pct = szui.num(fighting.hp, 0)
        if pct < 0 then
            pct = 0
        end
        if pct > 100 then
            pct = 100
        end
        table.insert(lines, string.format("Fighting %s (%d%%)", opp, pct))
        szui.show_combat(opp, pct)
    else
        szui.hide_combat()
    end

    local html = string.format(
        "<font color='#eee' style='font-size: %s; font-family: %s;'>%s</font>",
        szui.font_size_css(),
        szui.font_family_css():gsub('"', "'"),
        table.concat(lines, "<br>")
    )
    if szui.status and szui.status.echo then
        szui.status:echo(html)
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
