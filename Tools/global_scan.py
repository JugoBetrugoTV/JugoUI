"""JugoUI global scan -- lists every global a file reads or writes, from the compiled bytecode.

Run from the addon folder:  python Tools/global_scan.py
Needs `lupa` (pip install lupa). Nothing is executed: each file is only compiled.

  WRITES  = accidental globals (a missing `local`), the classic Lua bug
  UNKNOWN = globals that are read but neither defined by the addon, nor in Lua's standard library,
            nor in Tools/wow_globals.txt (the WoW API names this tool has been told about)
Pass --all to print every unknown name with its locations, --new to only list names that are not
yet in wow_globals.txt.
"""
import glob, os, struct, sys
from lupa.lua51 import LuaRuntime

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LUA_STD = set("""_G _VERSION assert collectgarbage error getfenv getmetatable ipairs load loadstring next pairs pcall print rawequal
rawget rawset select setfenv setmetatable tonumber tostring type unpack xpcall string table math os io debug coroutine
bit newproxy gcinfo module require arg""".split())

def read_known():
    p = os.path.join(ROOT, "Tools", "wow_globals.txt")
    if not os.path.exists(p):
        return set()
    return {l.split("#")[0].strip() for l in open(p, encoding="utf-8") if l.split("#")[0].strip()}

class R:
    def __init__(self, data):
        self.d, self.p = data, 0
    def take(self, n):
        b = self.d[self.p:self.p + n]; self.p += n; return b
    def u8(self): return self.take(1)[0]
    def i32(self): return struct.unpack("<i", self.take(4))[0]
    def sz(self): return struct.unpack("<Q", self.take(8))[0]
    def string(self):
        n = self.sz()
        return None if n == 0 else self.take(n)[:-1].decode("utf-8", "replace")

METHODS = []      # (name, line) of obj:Name() calls
FIELDS = set()    # every constant key assigned into a table: function X:Name, X.Name = ...

def func(r, out, fname):
    r.string(); r.i32(); r.i32(); r.u8(); r.u8(); r.u8(); r.u8()
    code = [struct.unpack("<I", r.take(4))[0] for _ in range(r.i32())]
    consts = []
    for _ in range(r.i32()):
        t = r.u8()
        if t == 0: consts.append(None)
        elif t == 1: consts.append(bool(r.u8()))
        elif t == 3: consts.append(struct.unpack("<d", r.take(8))[0])
        elif t == 4: consts.append(r.string())
        else: raise ValueError("bad constant type")
    for _ in range(r.i32()): func(r, out, fname)
    lines = [r.i32() for _ in range(r.i32())]
    for _ in range(r.i32()): r.string(); r.i32(); r.i32()
    for _ in range(r.i32()): r.string()
    for pc, ins in enumerate(code):
        op = ins & 0x3F
        if op == 11:                           # SELF: obj:Name(...)
            c = (ins >> 14) & 0x1FF
            if c & 256 and isinstance(consts[c & 255], str):
                METHODS.append((consts[c & 255], lines[pc] if pc < len(lines) else 0, fname))
        elif op == 9:                          # SETTABLE: t[K] = v
            b = (ins >> 23) & 0x1FF
            if b & 256 and isinstance(consts[b & 255], str):
                FIELDS.add(consts[b & 255])
        if op in (5, 7):                       # GETGLOBAL / SETGLOBAL
            name = consts[ins >> 14]
            out.append(("W" if op == 7 else "R", name, lines[pc] if pc < len(lines) else 0))

def scan(src, name, lua, dump):
    res = lua.eval(b"function(s, n) return loadstring(s, n) end")(src.encode("utf-8"), ("@" + name).encode("utf-8"))
    if isinstance(res, tuple):          # (nil, message)
        return None, res[1].decode("utf-8", "replace") if isinstance(res[1], bytes) else res[1]
    data = dump(res)
    r = R(bytes(data)); r.take(12)
    out = []; func(r, out, name)
    return out, None

def main():
    lua = LuaRuntime(unpack_returned_tuples=True, encoding=None)   # bytes in, bytes out (bytecode is binary)
    dump = lua.eval(b"string.dump")
    known = read_known() | LUA_STD
    per_file, defined = {}, set()
    for p in sorted(glob.glob(os.path.join(ROOT, "**", "*.lua"), recursive=True)):
        rel = os.path.relpath(p, ROOT).replace("\\", "/")
        if rel.startswith(("Libs/", "dist/", "Tools/")) and "LibActionButton" not in rel:
            continue
        out, err = scan(open(p, encoding="utf-8", errors="replace").read(), rel, lua, dump)
        if out is None:
            print("SYNTAX", rel, err); continue
        per_file[rel] = out
        for kind, name, line in out:
            if kind == "W": defined.add(name)
    writes, unknown = [], {}
    for rel, out in per_file.items():
        for kind, name, line in out:
            if kind == "W":
                writes.append((rel, line, name))
            elif name not in known and name not in defined:
                unknown.setdefault(name, []).append((rel, line))
    # expected globals: slash command registrations and our SavedVariables
    import re
    expected = re.compile(r"^(SLASH_[A-Z0-9]+|JugoUIDB|JugoUICharDB)$")
    writes = [w for w in writes if not expected.match(w[2])]
    print("== WRITES (assigned globals other than SLASH_* and the SavedVariables; each needs a reason)")
    for rel, line, name in writes:
        print("  %s:%d  %s" % (rel, line, name))
    if not writes:
        print("  none")
    print("\n== UNKNOWN reads: %d names" % len(unknown))
    if "--all" in sys.argv or "--new" in sys.argv:
        for name in sorted(unknown):
            locs = unknown[name]
            print("  %-42s %3d  %s:%d" % (name, len(locs), locs[0][0], locs[0][1]))
    if "--methods" in sys.argv:
        import difflib
        called = {}
        for name, line, rel in METHODS:
            called.setdefault(name, (rel, line))
        defined_names = sorted(FIELDS)
        print("\n== METHOD CALLS with no definition in the addon that look like a typo of one that exists")
        for name, (rel, line) in sorted(called.items()):
            if name in FIELDS:
                continue
            close = difflib.get_close_matches(name, defined_names, n=1, cutoff=0.86)
            if close:
                print("  %s:%d  :%s()   (did you mean %s?)" % (rel, line, name, close[0]))
        print("(%d distinct method names called, %d of them defined by the addon itself)" % (
            len(called), sum(1 for n in called if n in FIELDS)))
    sys.exit(1 if writes or unknown else 0)

main()
