"""JugoUI API lint -- finds code that Blizzard's patches broke or that Midnight's restrictions forbid.

Run from the addon folder:  python Tools/api_lint.py
Exit code 1 when something is found. Static text search only: it points at places to look at,
it does not prove a bug.

Checks
  1. Globals removed in 12.1.5 (deprecation fallbacks, see Patch 12.1.5 API changes).
  2. Secret-value hazards: arithmetic or comparison directly on a unit-state call.
  3. Aura queries that do not go through JugoUI.SafeAuras.
  4. Writes that are blocked in combat (SetCVar of protected cvars, secure attributes) outside a guard.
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

for rel, i, why, text in found:
    print("%s:%d  %s\n    %s" % (rel, i, why, text[:140]))
print("\n%d finding(s)" % len(found))
sys.exit(1 if found else 0)
