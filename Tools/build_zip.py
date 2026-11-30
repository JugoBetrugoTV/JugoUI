"""Builds dist/JugoUI-<version>.zip by hand (folder JugoUI/ inside), independent of CI and the packager.

    python Tools/build_zip.py

For a manual upload to Wago.io / a GitHub release, or as a fallback when the release workflow fails.
Leaves out .git, dist, Tools, .github, dot files and the CHANGELOG, then checks that every file the
TOCs and load.xml files reference is in the zip. Stdlib only.
"""
import os, re, sys, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
SKIP_DIRS = {".git", ".github", "dist", "Tools", "__pycache__"}
SKIP_FILES = {"CHANGELOG.md", "RELEASE_NOTES.md"}

version = re.search(r'VERSION = "([^"]+)"', open("Core/Constants.lua", encoding="utf-8").read()).group(1)
os.makedirs("dist", exist_ok=True)
out = os.path.join("dist", "JugoUI-%s.zip" % version)

names = []
for dirpath, dirs, files in os.walk("."):
    dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
    for f in files:
        if f.startswith(".") or f in SKIP_FILES:
            continue
        names.append(os.path.join(dirpath, f)[2:].replace("\\", "/"))

with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for n in sorted(names):
        z.write(n, "JugoUI/" + n)

inzip = set(zipfile.ZipFile(out).namelist())
missing = []


def ref(base, path):
    p = os.path.normpath(os.path.join(os.path.dirname(base), path.replace("\\", "/"))).replace("\\", "/")
    if "JugoUI/" + p not in inzip:
        missing.append((base, p))


for toc in [n for n in names if n.endswith(".toc")]:
    for line in open(toc, encoding="utf-8"):
        line = line.strip()
        if line and not line.startswith("#"):
            ref(toc, line)
            if line.endswith(".xml"):
                stack, seen = [line], set()
                while stack:
                    x = stack.pop()
                    if x in seen or not os.path.exists(x):
                        continue
                    seen.add(x)
                    for m in re.finditer(r'file="([^"]+)"', open(x, encoding="utf-8").read()):
                        ref(x, m.group(1))
                        if m.group(1).endswith(".xml"):
                            stack.append(os.path.normpath(os.path.join(os.path.dirname(x), m.group(1).replace("\\", "/"))))

print(out, len(names), "files", os.path.getsize(out), "bytes")
print("missing:", missing if missing else "none")
sys.exit(1 if missing else 0)
