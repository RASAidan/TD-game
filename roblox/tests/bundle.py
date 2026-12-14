"""Bundles src/shared/*.luau + tests/headless.luau into one file the Luau CLI can run.

Usage (from the roblox folder):  python tests/bundle.py > build/headless.luau && luau build/headless.luau
"""
import pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
out = ["local __mods, __cache = {}, {}",
       "local function __load(name) if __cache[name] == nil then __cache[name] = __mods[name]() end return __cache[name] end"]
for f in sorted((root / "src" / "shared").glob("*.luau")):
    src = f.read_text()
    if "game:GetService" in src or "Instance.new" in src:
        continue  # Roblox-only module, not part of the pure sim
    src = re.sub(r"--!strict\n", "", src, count=1)
    src = re.sub(r"require\(script\.Parent\.(\w+)\)", r'__load("\1")', src)
    out.append(f"__mods[{f.stem!r}] = function()\n{src}\nend")
test = (root / "tests" / "headless.luau").read_text()
out.append(test)
sys.stdout.write("\n".join(out))
