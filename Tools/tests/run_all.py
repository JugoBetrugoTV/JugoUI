"""Runs every JugoUI test suite (Lua with a stubbed WoW API, via lupa) and the two lint tools.

    python Tools/tests/run_all.py

Needs `lupa` (pip install lupa). No WoW client, no window: everything runs in this process list.
The stubs only approximate the game, so green here means "no Lua error and the expected values",
not "looks right in WoW".
"""
import os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SUITES = ["bars", "buffs_cast", "chat_skins", "config", "defaults", "locale", "medium", "medium2",
          "modules", "np", "pvp", "pve", "rf", "uf", "smooth", "compat", "taint", "stage1", "cdm", "fuzz"]

failed = []
for name in SUITES:
    r = subprocess.run([sys.executable, "-X", "utf8", "-I", "-u", os.path.join(HERE, name + "_test.py")],
                       capture_output=True, text=True, cwd=ROOT)
    lines = [l for l in r.stdout.splitlines() if l.startswith("[") or l.startswith("FAIL") or l.startswith("FUZZ")]
    summary = lines[-1] if lines else (r.stderr.strip().splitlines() or ["no output"])[-1]
    print("%-11s %s" % (name, summary))
    if r.returncode != 0:
        failed.append(name)
        for l in lines[:-1]:
            print("    " + l)

for tool in ("api_lint.py", "global_scan.py"):
    r = subprocess.run([sys.executable, "-X", "utf8", "-I", os.path.join(ROOT, "Tools", tool)],
                       capture_output=True, text=True, cwd=ROOT)
    print("%-11s %s" % (tool, "ok" if r.returncode == 0 else "FINDINGS"))
    if r.returncode != 0:
        failed.append(tool)
        print("    " + "\n    ".join(r.stdout.splitlines()[-12:]))

print("\n%s" % ("ALL GREEN" if not failed else "FAILED: " + ", ".join(failed)))
sys.exit(1 if failed else 0)
