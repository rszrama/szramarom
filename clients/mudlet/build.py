#!/usr/bin/env python3
"""Build clients/mudlet/SzramaRom-UI.mpackage from the Lua sources."""
from __future__ import annotations

import datetime
import tempfile
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SRC = ROOT / "src"
OUT_PKG = ROOT / "SzramaRom-UI.mpackage"
PACKAGE_NAME = "SzramaRom-UI"
AUTHOR = "Ryan Szrama"
TITLE = "SzramaRom Status Panel"
VERSION = "1.0.5"
DESCRIPTION = (
    "A bottom status panel for SzramaRom. Shows HP, mana, and moves gauges "
    "plus name, level, race, class, alignment, gold, silver, TNL, position, "
    "and a fighting indicator from GMCP Char.Vitals / Char.Status / Char.Base. "
    "Sends Core.Supports.Set including Room so Mudlet's Generic Mapper keeps "
    "receiving Room.Info. Commands: szui show, szui hide, szui reset."
)

# XML script order matters: core definitions first, then init, then events.
SCRIPTS = [
    {
        "name": "szui core",
        "files": ["core.lua", "panel.lua", "handlers.lua", "connect.lua",
                  "alias.lua", "init.lua"],
        "events": [],
        "run": None,
    },
    {
        "name": "szui init",
        "files": [],
        "events": ["sysLoadEvent"],
        "run": "szui.init()",
    },
    {
        "name": "szui vitals",
        "files": [],
        "events": ["gmcp.Char.Vitals"],
        "run": "if szui and szui.update_vitals then szui.update_vitals() end",
    },
    {
        "name": "szui status",
        "files": [],
        "events": ["gmcp.Char.Status"],
        "run": "if szui and szui.update_status then szui.update_status() end",
    },
    {
        "name": "szui base",
        "files": [],
        "events": ["gmcp.Char.Base"],
        "run": "if szui and szui.update_base then szui.update_base() end",
    },
    {
        "name": "szui connect",
        "files": [],
        "events": ["sysConnectionEvent", "sysProtocolEnabled"],
        "run": "if szui and szui.on_connect then szui.on_connect(...) end",
    },
    {
        "name": "szui resize",
        "files": [],
        "events": ["sysWindowResizeEvent", "sysSettingChanged"],
        "run": "if szui and szui.on_resize then szui.on_resize() end",
    },
]


def read_lua(name: str) -> str:
    return (SRC / name).read_text(encoding="utf-8")


def compose_script(entry: dict) -> str:
    parts = [read_lua(name) for name in entry["files"]]
    if entry["run"]:
        parts.append(entry["run"] + "\n")
    text = "\n".join(parts)
    if not text.endswith("\n"):
        text += "\n"
    return text


def xml_text(parent: ET.Element, tag: str, text: str = "") -> ET.Element:
    el = ET.SubElement(parent, tag)
    el.text = text
    return el


def build_xml() -> ET.ElementTree:
    # Mudlet accepts 1.001 as a common package schema version.
    root = ET.Element("MudletPackage", version="1.001")
    script_pkg = ET.SubElement(root, "ScriptPackage")
    group = ET.SubElement(script_pkg, "ScriptGroup", isActive="yes", isFolder="yes")
    xml_text(group, "name", "SzramaRom UI")
    xml_text(group, "packageName", PACKAGE_NAME)
    xml_text(group, "script", "")
    ET.SubElement(group, "eventHandlerList")

    for entry in SCRIPTS:
        node = ET.SubElement(group, "Script", isActive="yes", isFolder="no")
        xml_text(node, "name", entry["name"])
        xml_text(node, "packageName", PACKAGE_NAME)
        xml_text(node, "script", compose_script(entry))
        ev = ET.SubElement(node, "eventHandlerList")
        for event in entry["events"]:
            xml_text(ev, "string", event)

    alias_pkg = ET.SubElement(root, "AliasPackage")
    ag = ET.SubElement(alias_pkg, "AliasGroup", isActive="yes", isFolder="yes")
    xml_text(ag, "name", "SzramaRom UI")
    xml_text(ag, "script", "")
    xml_text(ag, "command", "")
    xml_text(ag, "packageName", PACKAGE_NAME)
    xml_text(ag, "regex", "")
    alias = ET.SubElement(ag, "Alias", isActive="yes", isFolder="no")
    xml_text(alias, "name", "szui")
    xml_text(alias, "script", "if szui and szui.on_alias then\n"
             "    szui.on_alias(matches[2])\n"
             "end\n")
    xml_text(alias, "command", "")
    xml_text(alias, "packageName", PACKAGE_NAME)
    xml_text(alias, "regex", r"^szui(?:\s+(show|hide|reset))?$")

    tree = ET.ElementTree(root)
    return tree


def indent(elem: ET.Element, level: int = 0) -> None:
    """Pretty-print without touching text-heavy <script> bodies."""
    if elem.tag == "script" and elem.text and elem.text.strip():
        # Keep script text as-is; only tidy trailing siblings.
        if len(elem) == 0:
            return
    i = "\n" + level * "  "
    if len(elem):
        if not elem.text or not elem.text.strip():
            if elem.tag != "script":
                elem.text = i + "  "
        for child in elem:
            indent(child, level + 1)
        if not child.tail or not child.tail.strip():
            child.tail = i
    if level and (not elem.tail or not elem.tail.strip()):
        elem.tail = i


def config_lua() -> str:
    created = datetime.date.today().isoformat()
    desc = DESCRIPTION.replace("\\", "\\\\").replace('"', '\\"')
    return (
        f'mpackage = "{PACKAGE_NAME}"\n'
        f'author = "{AUTHOR}"\n'
        f'title = "{TITLE}"\n'
        f'description = "{desc}"\n'
        f'created = "{created}"\n'
        f'version = "{VERSION}"\n'
    )


def build() -> Path:
    staging = Path(tempfile.mkdtemp(prefix="szui-mpackage-"))
    tree = build_xml()
    indent(tree.getroot())
    xml_path = staging / f"{PACKAGE_NAME}.xml"
    config_path = staging / "config.lua"

    # XML declaration + doctype, then the tree.
    ET.register_namespace("", "")  # no default ns
    xml_body = ET.tostring(tree.getroot(), encoding="unicode")
    xml_path.write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        "<!DOCTYPE MudletPackage>\n" + xml_body + "\n",
        encoding="utf-8",
    )
    config_path.write_text(config_lua(), encoding="utf-8")

    if OUT_PKG.exists():
        OUT_PKG.unlink()
    with zipfile.ZipFile(OUT_PKG, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.write(config_path, "config.lua")
        zf.write(xml_path, f"{PACKAGE_NAME}.xml")
    print(f"Wrote {OUT_PKG} ({OUT_PKG.stat().st_size} bytes)")
    return OUT_PKG


if __name__ == "__main__":
    build()
