"""Builds Lanternfall.rbxlx (a Roblox place file) from the scripts in src/.

Usage, from the roblox folder:   python tools/build_place.py
Then in Roblox Studio: File > Open from File... > Lanternfall.rbxlx

Layout it creates (same as default.project.json for Rojo):
  ReplicatedStorage/Lanternfall                         <- src/shared  (ModuleScripts)
  ServerScriptService/LanternfallServer                 <- src/server  (Main = Script, rest ModuleScripts)
  StarterPlayer/StarterPlayerScripts/LanternfallClient  <- src/client  (Main = LocalScript, rest ModuleScripts)
"""
import pathlib
from xml.sax.saxutils import escape

root = pathlib.Path(__file__).resolve().parent.parent
ref = [0]


def next_ref():
    ref[0] += 1
    return f"RBX{ref[0]:08X}"


def item(cls, name, children="", source=None, props_extra=""):
    props = f'<string name="Name">{escape(name)}</string>{props_extra}'
    if source is not None:
        assert "]]>" not in source, f"{name}: source contains ]]>"
        props += f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>'
    return f'<Item class="{cls}" referent="{next_ref()}"><Properties>{props}</Properties>{children}</Item>'


def script_folder(path, folder_name):
    kids = []
    for f in sorted(path.glob("*.luau")):
        src = f.read_text(encoding="utf-8")
        stem = f.name[: -len(".luau")]
        if stem.endswith(".server"):
            kids.append(item("Script", stem[: -len(".server")], source=src))
        elif stem.endswith(".client"):
            kids.append(item("LocalScript", stem[: -len(".client")], source=src))
        else:
            kids.append(item("ModuleScript", stem, source=src))
    return item("Folder", folder_name, "".join(kids))


xml = (
    '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
    'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
    + item("Workspace", "Workspace")
    # Lighting.Technology isn't scriptable, so the place file sets it: 4 = Future (best lanterns).
    + item("Lighting", "Lighting", props_extra='<token name="Technology">4</token>')
    + item("ReplicatedStorage", "ReplicatedStorage", script_folder(root / "src" / "shared", "Lanternfall"))
    + item("ServerScriptService", "ServerScriptService", script_folder(root / "src" / "server", "LanternfallServer"))
    + item("StarterPlayer", "StarterPlayer",
           item("StarterPlayerScripts", "StarterPlayerScripts", script_folder(root / "src" / "client", "LanternfallClient")))
    + "</roblox>"
)
out = root / "Lanternfall.rbxlx"
out.write_text(xml, encoding="utf-8")
print(f"Wrote {out} ({len(xml) // 1024} KB)")
