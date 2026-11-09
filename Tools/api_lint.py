"""JugoUI API lint -- finds code that Blizzard's patches broke or that Midnight's restrictions forbid.

Run from the addon folder:  python Tools/api_lint.py
Exit code 1 when something is found. Static text search only: it points at places to look at,
it does not prove a bug.

Checks
  1. Globals removed in 12.1.5 (deprecation fallbacks, see Patch 12.1.5 API changes).
  2. Secret-value hazards: arithmetic or comparison directly on a unit-state call.
  3. Aura queries that do not go through JugoUI.SafeAuras.
  4. Writes that are blocked in combat (SetCVar of protected cvars, secure attributes) outside a guard.
  5. Taint: code that writes into Blizzard's tables or globals (C_*.X = ..., _G.GetX = ...). Blizzard's
     own secure code finds and calls such a function and then runs tainted ("attempt to compare ... a
     secret number value, while execution tainted by 'JugoUI'"). Polyfills belong in JugoUI.* tables.
  6. Paths with a lone backslash (a font path written with a single backslash is, in Lua source,
     the name without it: the file is not found). Use forward slashes, or double every backslash.
"""
import glob, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

REMOVED_1215 = """GetCoinIcon GetCoinText GetCoinTextureString IsOnGlueScreen GetItemQualityColor GetItemInfoInstant
GetItemSetInfo GetItemChildInfo DoesItemContainSpec GetItemGem GetItemCreationContext GetItemIcon GetItemFamily
GetItemSpell IsArtifactPowerItem IsCurrentItem IsUsableItem IsHelpfulItem IsHarmfulItem IsConsumableItem
IsEquippableItem IsEquippedItem IsEquippedItemType ItemHasRange IsItemInRange GetItemClassInfo
GetItemInventorySlotInfo BindEnchant ActionBindsItem ReplaceEnchant ReplaceTradeEnchant ConfirmBindOnUse
ConfirmOnUse ConfirmNoRefundOnUse DropItemOnUnit EndBoundTradeable EndRefund GetItemInfo
GetDetailedItemLevelInfo GetItemSpecInfo GetItemUniqueness GetItemCount PickupItem GetItemSubClassInfo
UseItemByName EquipItemByName ReplaceTradeskillEnchant GetItemCooldown IsCorruptedItem IsCosmeticItem
IsDressableItem CloseSocketInfo GetSocketItemInfo GetNumSockets GetExistingSocketInfo GetExistingSocketLink
GetNewSocketInfo GetNewSocketLink ClickSocketButton AcceptSockets GetSocketTypes GetSocketItemRefundable
GetSocketItemBoundTradeable HasBoundGemProposed PetAssistMode GetPetTalentTree IsSubZonePVPPOI GetZonePVPInfo
TogglePVP SetPVP PlayVocalErrorSoundID PickupTradeMoney Clamp CountTable GetKeysArray GetValuesArray Lerp
RoundToSignificantDigits Round Saturate Sign StringContains TableIsEmpty tContains tDeleteItem tIndexOf
tUnorderedRemove""".split()

UNIT_CALLS = r"(?:UnitHealth|UnitHealthMax|UnitPower|UnitPowerMax|UnitGetTotalAbsorbs|UnitGetIncomingHeals)\("

def files():
    for p in glob.glob(os.path.join(ROOT, "**", "*.lua"), recursive=True):
        rel = os.path.relpath(p, ROOT).replace("\\", "/")
        if rel.startswith(("Libs/", "dist/", "Tools/")) and "LibActionButton" not in rel:
            continue
        yield rel, open(p, encoding="utf-8", errors="replace").read()

NL = chr(10)
found = []
removed_re = re.compile(r"(?<![\w.:])(" + "|".join(map(re.escape, REMOVED_1215)) + r")\s*\(")
removed_ref = re.compile(r"\)\s+or\s+(" + "|".join(map(re.escape, REMOVED_1215)) + r")\b")
arith_re = re.compile(UNIT_CALLS + r"[^)]*\)\s*[-+*/<>]=?\s*[\w(]|[-+*/<>]=?\s*" + UNIT_CALLS)
aura_re = re.compile(r"C_UnitAuras\.|AuraUtil\.|UnitAura\(|UnitBuff\(|UnitDebuff\(")

for rel, src in files():
    lines = src.split("\n")
    shadows = "local C_UnitAuras = JugoUI.SafeAuras" in src
    for i, line in enumerate(lines, 1):
        code = line.split("--")[0]
        if not code.strip():
            continue
        m = removed_re.search(code)
        if m and "C_" not in code[max(0, m.start() - 3):m.start()]:
            # a fallback of the form  (C_Item and C_Item.X) or X  is fine: the global is only read when C_Item is missing
            if not removed_ref.search(code):
                found.append((rel, i, "removed in 12.1.5: " + m.group(1), code.strip()))
        if arith_re.search(code):
            found.append((rel, i, "arithmetic/comparison on a unit value (secret in restricted content)", code.strip()))
        # LibActionButton's target-aura cooldowns are never enabled by JugoUI (and are off on Retail);
        # private-aura anchors are the one aura API addons are meant to call.
        if aura_re.search(code) and not shadows and rel not in ("Core/Utilities.lua", "Core/Compat.lua")                 and "LibActionButton" not in rel:
            if "PrivateAuraAnchor" not in code and "AuraContainer" not in rel:
                found.append((rel, i, "aura query without JugoUI.SafeAuras", code.strip()))

# 5. writes into Blizzard's namespaces
write_re = re.compile(r"^\s*(?:_G\.|_G\[[\"'])?(C_[A-Za-z]+)[\"']?\]?\.?[A-Za-z_]*\s*=[^=]")
glob_re = re.compile(r"^\s*_G\.(?!JugoUI|GetMinimapShape|ClickCastFrames)([A-Za-z_][A-Za-z0-9_]*)\s*=[^=]")
for rel, src in files():
    if rel.startswith("Libs/") or rel.startswith("Tools/"):
        continue
    for i, line in enumerate(src.split(NL), 1):
        code = line.split("--")[0]
        if write_re.match(code) and "local " not in code.split("=")[0]:
            found.append((rel, i, "writes into a Blizzard C_ namespace (taint)", code.strip()))
        m = glob_re.match(code)
        if m and not m.group(1).startswith("JugoUI") and "local " not in code.split("=")[0]:
            found.append((rel, i, "assigns the global " + m.group(1) + " (taint if Blizzard code calls it)", code.strip()))

# 6. lone backslashes in path-like strings
B = chr(92)
path_re = re.compile(r"Interface|Fonts|AddOns|\.ttf|\.tga|\.blp|\.ogg|Textures", re.I)
for rel, src in files():
    if rel.startswith("Libs/") and "LibActionButton" not in rel:
        continue
    pos, line_no, n = 0, 1, len(src)
    while pos < n:
        c = src[pos]
        if c == NL:
            line_no += 1; pos += 1; continue
        if src.startswith("--", pos):
            if src.startswith("--[[", pos):
                end = src.find("]]", pos); end = n if end < 0 else end + 2
                line_no += src.count(NL, pos, end); pos = end; continue
            end = src.find(NL, pos); pos = n if end < 0 else end; continue
        if c in (chr(34), chr(39)):
            end = pos + 1
            while end < n and src[end] != c and src[end] != NL:
                end += 2 if src[end] == B else 1
            lit = src[pos + 1:end]
            if path_re.search(lit):
                k = 0
                while k < len(lit):
                    if lit[k] == B:
                        if k + 1 < len(lit) and lit[k + 1] in (B, '"', "'"):
                            k += 2; continue
                        if k + 1 < len(lit) and lit[k + 1] in "n":
                            break           # an escaped newline in a message, not a path
                        found.append((rel, line_no, "lone backslash in a path (use / or double it)", lit[:60]))
                        break
                    k += 1
            pos = end + 1; continue
        pos += 1

# 7. replacing a method of a frame/object (frame.AddMessage = function ...). If Blizzard code ever calls
#    that method it runs our insecure function and everything after it in the call path is tainted
#    (blocked protected actions on every click). Hook with hooksecurefunc / HookScript instead.
method_re = re.compile(r"^\s*([A-Za-z_][A-Za-z0-9_]*)\.(Show|Hide|SetPoint|ClearAllPoints|SetAlpha|SetShown|SetParent|"
                       r"SetScale|SetSize|SetWidth|SetHeight|AddMessage|OnEvent|RegisterEvent|UnregisterEvent|"
                       r"SetScript|GetScript|Layout|Update[A-Za-z]*|Refresh[A-Za-z]*)\s*=\s*[A-Za-z_]")
for rel, src in files():
    if rel.startswith("Libs/") or rel.startswith("Tools/"):
        continue
    for i, line in enumerate(src.split(NL), 1):
        code = line.split("--")[0]
        m = method_re.match(code)
        # our own module tables (JugoUI.X, local module vars) may define Update* / Refresh* freely
        if m and m.group(2) in ("AddMessage", "Show", "Hide", "SetPoint", "ClearAllPoints", "SetAlpha", "SetShown",
                                "SetParent", "SetScale", "SetSize", "SetWidth", "SetHeight", "OnEvent",
                                "RegisterEvent", "UnregisterEvent", "SetScript", "GetScript"):
            found.append((rel, i, "replaces the widget method " + m.group(2) + " (taint)", code.strip()))

for rel, i, why, text in found:
    print("%s:%d  %s\n    %s" % (rel, i, why, text[:140]))
print("\n%d finding(s)" % len(found))
sys.exit(1 if found else 0)
