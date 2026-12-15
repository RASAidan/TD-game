"""Headless balance sim runner: python tools/run_sim.py [seeds]. Needs D:\\game\\luau-tool\\luau.exe."""
import subprocess, sys, pathlib
t = pathlib.Path(__file__).parent
cfg = (t.parent / "src" / "shared" / "Config.luau").read_text(encoding="utf-8")
stub = "local Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }\nlocal Color3 = { fromRGB = function() return 0 end }\n"
(t / "_config_sim.luau").write_text(stub + cfg, encoding="utf-8")
script = "econ" if len(sys.argv) > 1 and sys.argv[1] == "econ" else "sim"
(t / "_n.luau").write_text(f"return {int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 200}", encoding="utf-8")
opts = {k: v for k, v in (a.split("=", 1) for a in sys.argv[2:] if "=" in a)}
(t / "_opts.luau").write_text("return {" + ", ".join(f"{k} = {float(v)}" for k, v in opts.items()) + "}", encoding="utf-8")
r = subprocess.run([r"D:\game\luau-tool\luau.exe", str(t / (script + ".luau"))], capture_output=True, text=True)
print(r.stdout + r.stderr)
