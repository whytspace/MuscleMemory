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

-- WoW Forever spells come in ranks: one spellbook entry per known rank, same name, subName "Rank N".
-- Maps every known ranked spell id to its family's known rank ids, lowest rank first.
local rankFamilies

-- The rank number in a "Rank N" subtext (any locale), or nil.
local function rankNumber(subtext)
  return tonumber(subtext:match("^%D*(%d+)%D*$"))
end

local function buildRankFamilies()
  local byName, complete = {}, true
  for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
    local lineInfo = C_SpellBook.GetSpellBookSkillLineInfo(line)
    for index = lineInfo.itemIndexOffset + 1, lineInfo.itemIndexOffset + lineInfo.numSpellBookItems do
      local item = C_SpellBook.GetSpellBookItemInfo(index, Enum.SpellBookSpellBank.Player)
      if item.itemType == Enum.SpellBookItemType.Spell then
        -- subName stays empty until the spell's text has loaded.
        local rank = rankNumber(item.subName)
        complete = complete and item.subName ~= ""
        if rank then
          byName[item.name] = byName[item.name] or {}
          table.insert(byName[item.name], { rank = rank, spellId = item.spellID })
        end
      end
    end
  end

  local families = {}
  for _, entries in pairs(byName) do
    table.sort(entries, function(left, right)
      return left.rank < right.rank
    end)
    local family = {}
    for _, entry in ipairs(entries) do
      family[#family + 1] = entry.spellId
      families[entry.spellId] = family
    end
  end
  return families, complete
end

-- The known rank ids of the spell's family, lowest first; nil for a spell without ranks or one not known.
function Spells.KnownRanks(spellId)
  -- Retail has no ranks, though some subtexts carry a number.
  if not MM.Specs.IsForever() then
    return nil
  end
  if not rankFamilies then
    local families, complete = buildRankFamilies()
    if not complete then
      return families[spellId]
    end
    rankFamilies = families
  end
  return rankFamilies[spellId]
end

-- The spell's name, with its rank when it has one: "Arcane Shot (Rank 2)".
function Spells.DisplayName(spellId)
  local info = Spells.GetInfo(spellId)
  if not info then
    return nil
  end
  local subtext = C_Spell.GetSpellSubtext(spellId) or ""
  return MM.Specs.IsForever() and rankNumber(subtext) and string.format("%s (%s)", info.name, subtext) or info.name
end

-- The spell as a macro names it: the plain name casts the highest known rank, "Name(Rank N)" a lower one.
function Spells.MacroName(spellId)
  local info = Spells.GetInfo(spellId)
  local ranks = Spells.KnownRanks(spellId)
  if ranks and ranks[#ranks] ~= spellId then
    return string.format("%s(%s)", info.name, C_Spell.GetSpellSubtext(spellId))
  end
  return info and info.name
end

function Spells.ResetRanks()
  rankFamilies = nil
end

-- Forever: the rank the current pet knows of a ranked pet spell. The pet spellbook lists only that one rank.
-- The pet spellbook index and spell id of the first pet spell `matches` accepts.
local function findPetSpell(matches)
  -- HasPetSpells returns nothing while no pet is out.
  for index = 1, C_SpellBook.HasPetSpells() or 0 do
    local item = C_SpellBook.GetSpellBookItemInfo(index, Enum.SpellBookSpellBank.Pet)
    if item.spellID and matches(item) then
      return index, item.spellID
    end
  end
  return nil
end

local function petRank(spellId)
  local info = Spells.GetInfo(spellId)
  if not (MM.Specs.IsForever() and info and rankNumber(C_Spell.GetSpellSubtext(spellId) or "")) then
    return nil
  end
  local _, petSpellId = findPetSpell(function(item)
    return item.name == info.name
  end)
  return petSpellId
end

-- The rank a slot places: its own id, or with a rank offset the highest known rank minus that offset
-- (nil when the offset reaches past the known ranks). A pet spell follows the rank the pet knows.
function Spells.ResolveRank(spellId, rankOffset)
  if not rankOffset then
    return spellId
  end
  local ranks = Spells.KnownRanks(spellId)
  if ranks then
    return ranks[#ranks - rankOffset]
  end
  local petSpellId = petRank(spellId)
  if petSpellId then
    return rankOffset == 0 and petSpellId or nil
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

-- A pet spell only picks up from the pet spellbook.
function Spells.Pickup(spellId)
  local petIndex = findPetSpell(function(item)
    return item.spellID == spellId
  end)
  if petIndex then
    C_SpellBook.PickupSpellBookItem(petIndex, Enum.SpellBookSpellBank.Pet)
  else
    C_Spell.PickupSpell(spellId)
  end
  return true
end
