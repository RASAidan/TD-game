"""Builds Battle.rbxlx from v1/src. Run from v1/: python tools/build_place.py
Layout: ReplicatedStorage/V1 <- shared; ServerScriptService/V1Server <- server; StarterPlayerScripts/V1Client <- client."""
import pathlib
from xml.sax.saxutils import escape

root = pathlib.Path(__file__).resolve().parent.parent
ref = [0]
def nr():
    ref[0] += 1
    return f"RBX{ref[0]:08X}"
def item(cls, name, children="", source=None, extra=""):
    props = f'<string name="Name">{escape(name)}</string>{extra}'
    if source is not None:
        assert "]]>" not in source
        props += f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>'
    return f'<Item class="{cls}" referent="{nr()}"><Properties>{props}</Properties>{children}</Item>'
def folder(path, name):
    kids = []
    for f in sorted(path.glob("*.luau")):
        s, stem = f.read_text(encoding="utf-8"), f.name[:-5]
        if stem.endswith(".server"): kids.append(item("Script", stem[:-7], source=s))
        elif stem.endswith(".client"): kids.append(item("LocalScript", stem[:-7], source=s))
        else: kids.append(item("ModuleScript", stem, source=s))
    return item("Folder", name, "".join(kids))
def folder_from(files, name):
    kids = []
    for f in files:
        src, stem = f.read_text(encoding="utf-8"), f.name[:-5]
        if stem.endswith(".server"): kids.append(item("Script", stem[:-7], source=src))
        elif stem.endswith(".client"): kids.append(item("LocalScript", stem[:-7], source=src))
        else: kids.append(item("ModuleScript", stem, source=src))
    return item("Folder", name, "".join(kids))
def place(server, client):
    return ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
       'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
       + item("Workspace", "Workspace") + item("Lighting", "Lighting")
       + item("ReplicatedStorage", "ReplicatedStorage", folder(root/"src"/"shared", "V1"))
       + item("ServerScriptService", "ServerScriptService", server)
       + item("StarterPlayer", "StarterPlayer", item("StarterPlayerScripts", "StarterPlayerScripts", client))
       + "</roblox>")
def write(name, xml):
    out = root / name
    out.write_text(xml, encoding="utf-8")
    print(f"Wrote {out} ({len(xml)//1024} KB)")

# Battle place
write("Battle.rbxlx", place(folder(root/"src"/"server", "V1Server"), folder(root/"src"/"client", "V1Client")))
# Kingdom place: shared economy modules + kingdom entry/client
srv = root/"src"/"server"
k_server = [srv/f"{n}.luau" for n in ("ProfileService", "Analytics", "KingdomService", "TreasuryService", "HandoffService", "DebugLog", "AlphaService")] + sorted((root/"src"/"kingdom"/"server").glob("*.luau"))
k_client = sorted((root/"src"/"kingdom"/"client").glob("*.luau")) + [root/"src"/"client"/"DebugOverlay.luau"]
write("Kingdom.rbxlx", place(folder_from(k_server, "V1Server"), folder_from(k_client, "V1Client")))
