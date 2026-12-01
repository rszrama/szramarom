-- SzramaRom UI: command-line alias body (matches[2] is show, hide, or reset).

function szui.on_alias(argument)
    if argument == "hide" then
        szui.hide()
        echo("SzramaRom UI hidden. Type 'szui show' to restore.\n")
    elseif argument == "show" then
        szui.show()
        echo("SzramaRom UI shown.\n")
    elseif argument == "reset" then
        szui.reset()
        echo("SzramaRom UI reset.\n")
    else
        echo("Usage: szui show | szui hide | szui reset\n")
    end
end
