local ADDON_NAME, MM = ...

local Spells = {}
MM.Spells = Spells

function Spells.GetInfo(spellId)
  if not spellId then
    return nil
  end

  local info = C_Spell.GetSpellInfo(spellId)
  if not info then
    return nil
  end
  return {
    name = info.name,
    icon = info.iconID,
    spellId = spellId,
  }
end

-- Spec/talent overrides (e.g. Chrono Flames replacing Living Flame) drag from
-- the spellbook with the override id, but only the base spell is "known" and
-- placeable. Map an override back to its base; other ids return unchanged.
function Spells.GetBaseSpell(spellId)
  if not spellId then
    return nil
  end
  local ok, base = pcall(FindBaseSpellByID, spellId)
  if ok and type(base) == "number" and base > 0 then
    return base
  end
  return spellId
end

function Spells.IsKnown(spellId)
  if not spellId then
    return false
  end

  if IsPlayerSpell(spellId) or C_SpellBook.IsSpellKnown(spellId) or IsSpellKnown(spellId) then
    return true
  end

  local ok, known = pcall(IsSpellKnown, spellId, true)
  if ok and known then
    return true
  end

  local base = Spells.GetBaseSpell(spellId)
  if base ~= spellId then
    return Spells.IsKnown(base)
  end

  return false
end

function Spells.IsOnActionSlot(spellId, slot)
  if not spellId or not slot then
    return false
  end

  -- Returns nil (not an empty table) when the spell isn't on any bar, and for
  -- spells it doesn't index at all (e.g. the Single Button Assistant action).
  local slots = C_ActionBar.FindSpellActionButtons(spellId)
  if type(slots) ~= "table" then
    return false
  end

  for _, actionSlot in ipairs(slots) do
    if actionSlot == slot then
      return true
    end
  end

  return false
end

-- The Single Button Assistant ("Assisted Combat") is a real, castable spell
-- whose id stays stable while its icon/tooltip track the recommended ability.
-- The bar doesn't expose it through FindSpellActionButtons and IsPlayerSpell
-- doesn't report it, so it needs the dedicated C_AssistedCombat queries.
function Spells.GetAssistedCombatActionSpell()
  return C_AssistedCombat.GetActionSpell()
end

function Spells.IsAssistedCombatActionSpell(spellId)
  if not spellId then
    return false
  end
  return Spells.GetAssistedCombatActionSpell() == spellId
end

function Spells.IsAssistedCombatAvailable()
  return C_AssistedCombat.IsAvailable() == true
end

function Spells.IsAssistedCombatSlot(slot)
  if not slot then
    return false
  end
  return C_ActionBar.IsAssistedCombatAction(slot) == true
end

function Spells.Pickup(spellId)
  C_Spell.PickupSpell(spellId)
  return true
end
