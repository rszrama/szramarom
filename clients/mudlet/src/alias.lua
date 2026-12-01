-- SzramaRom UI: command-line alias body (matches[2] is show or hide).

function szui.on_alias(argument)
    if argument == "hide" then
        szui.hide()
        echo("SzramaRom UI hidden. Type 'szui show' to restore.\n")
    elseif argument == "show" then
        szui.show()
        echo("SzramaRom UI shown.\n")
    else
        echo("Usage: szui show | szui hide\n")
    end
end
